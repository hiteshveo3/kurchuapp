import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const supabaseUrl = requiredEnv("SUPABASE_URL");
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Missing authorization header" }, 401);

    const userClient = createClient(supabaseUrl, requiredEnv("SUPABASE_ANON_KEY"), {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false },
    });
    const adminClient = createClient(
      supabaseUrl,
      requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
      { auth: { persistSession: false } },
    );
    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) return json({ error: "Invalid session" }, 401);

    const body = await req.json().catch(() => ({}));
    const invoiceId = cleanString(body.invoice_id);
    if (!isUuid(invoiceId)) return json({ error: "A valid invoice_id is required" }, 400);

    // Reading through the caller client enforces invoice ownership via RLS.
    const { data: payment, error: paymentError } = await userClient
      .from("crypto_payments")
      .select(
        "id, company_id, invoice_id, order_id, provider_invoice_id, provider_payment_id, status, price_amount, price_currency, pay_amount, actually_paid, pay_currency, pay_address, outcome_amount, outcome_currency, invoice_url, fee_percent, is_fee_paid_by_user, created_at, updated_at",
      )
      .eq("invoice_id", invoiceId)
      .eq("provider", "nowpayments")
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (paymentError) return json({ error: "Payment status could not be loaded" }, 400);
    if (!payment) return json({ status: "not_started", invoice_id: invoiceId });

    if (["confirmed", "finished", "refunded"].includes(cleanString(payment.status))) {
      return json(payment);
    }

    const providerInvoiceId = cleanString(payment.provider_invoice_id);
    const providerPaymentIdFromDb = cleanString(payment.provider_payment_id);
    if (!providerInvoiceId && !providerPaymentIdFromDb) return json(payment);

    const { data: settings } = await adminClient
      .from("payment_settings")
      .select("crypto_test_mode")
      .eq("company_id", payment.company_id)
      .maybeSingle();
    const testMode = resolveTestMode(settings?.crypto_test_mode);
    const apiBase = testMode
      ? "https://api-sandbox.nowpayments.io/v1"
      : "https://api.nowpayments.io/v1";
    const providerResponse = providerPaymentIdFromDb
      ? await fetch(`${apiBase}/payment/${providerPaymentIdFromDb}`, {
        headers: { "x-api-key": requiredEnv("NOWPAYMENTS_API_KEY") },
      })
      : await fetch(`${apiBase}/invoice/${providerInvoiceId}`, {
        headers: { "x-api-key": requiredEnv("NOWPAYMENTS_API_KEY") },
      });

    if (!providerResponse.ok) {
      console.error(
        "NOWPayments payment refresh failed",
        providerResponse.status,
        (await providerResponse.text()).slice(0, 300),
      );
      return json({ ...payment, refresh_delayed: true, test_mode: testMode });
    }

    const providerData = await providerResponse.json();
    const status = normalizeStatus(
      cleanString(
        providerData.payment_status || providerData.invoice_status || providerData.status,
      ),
    );
    const providerPaymentId = cleanString(
      providerData.payment_id ||
        (providerPaymentIdFromDb ? providerData.id : "") ||
        payment.provider_payment_id,
    );
    const eventKey = await sha256Hex([
      "server-refresh",
      providerInvoiceId,
      providerPaymentId,
      status,
      cleanString(providerData.actually_paid),
      cleanString(providerData.outcome_amount),
    ].join(":"));

    const { error: processError } = await adminClient.rpc("process_nowpayments_ipn", {
      p_order_id: cleanString(providerData.order_id || payment.order_id),
      p_provider_invoice_id: providerInvoiceId,
      p_provider_payment_id: providerPaymentId,
      p_purchase_id: cleanString(providerData.purchase_id),
      p_status: status,
      p_price_amount: toNullableNumber(providerData.price_amount || payment.price_amount),
      p_price_currency: cleanString(
        providerData.price_currency || payment.price_currency,
      ),
      p_pay_amount: toNullableNumber(providerData.pay_amount || payment.pay_amount),
      p_actually_paid: toNullableNumber(
        providerData.actually_paid || payment.actually_paid,
      ),
      p_pay_currency: cleanString(providerData.pay_currency || payment.pay_currency),
      p_pay_address: cleanString(providerData.pay_address || payment.pay_address),
      p_outcome_amount: toNullableNumber(
        providerData.outcome_amount || payment.outcome_amount,
      ),
      p_outcome_currency: cleanString(
        providerData.outcome_currency || payment.outcome_currency,
      ),
      p_signature: "server-refresh",
      p_payload: providerData,
      p_event_key: eventKey,
    });
    if (processError) console.error("Payment refresh processing failed", processError);

    const { data: refreshed } = await userClient
      .from("crypto_payments")
      .select(
        "id, company_id, invoice_id, order_id, provider_invoice_id, provider_payment_id, status, price_amount, price_currency, pay_amount, actually_paid, pay_currency, pay_address, outcome_amount, outcome_currency, invoice_url, fee_percent, is_fee_paid_by_user, created_at, updated_at",
      )
      .eq("id", payment.id)
      .maybeSingle();
    return json({ ...(refreshed ?? payment), test_mode: testMode });
  } catch (error) {
    console.error("refresh-nowpayments-payment failed", error);
    return json({ error: readableError(error) }, 500);
  }
});

function normalizeStatus(value: string): string {
  const status = value.trim().toLowerCase();
  if (status === "paid") return "finished";
  if (status === "unpaid") return "waiting";
  return status || "unknown";
}

function resolveTestMode(databaseValue: unknown): boolean {
  const envValue = cleanString(Deno.env.get("NOWPAYMENTS_TESTING_MODE")).toLowerCase();
  if (envValue === "true") return true;
  if (envValue === "false") return false;
  return databaseValue !== false;
}

function cleanString(value: unknown): string {
  if (typeof value === "string") return value.trim();
  if (typeof value === "number" && Number.isFinite(value)) return String(value);
  return "";
}

function toNullableNumber(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return null;
}

async function sha256Hex(message: string): Promise<string> {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(message));
  return Array.from(new Uint8Array(bytes))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function isUuid(value: string): boolean {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
    .test(value);
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not configured`);
  return value;
}

function readableError(error: unknown): string {
  return error instanceof Error ? error.message : "Unexpected error";
}

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
