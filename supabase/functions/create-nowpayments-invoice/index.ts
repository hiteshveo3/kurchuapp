import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

type InvoiceRow = {
  id: string;
  company_id: string;
  invoice_number: string;
  amount: number | string;
  currency: string;
  status: string | null;
};

type PaymentSettingsRow = {
  crypto_enabled: boolean;
  crypto_test_mode: boolean;
  default_pay_currency: string | null;
  client_pays_provider_fee: boolean;
  client_fee_percent: number | string | null;
};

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
    const requestedPayCurrency = cleanString(body.pay_currency).toLowerCase();
    if (!isUuid(invoiceId)) return json({ error: "A valid invoice_id is required" }, 400);
    if (requestedPayCurrency && !/^[a-z0-9]{2,24}$/.test(requestedPayCurrency)) {
      return json({ error: "Invalid payment currency" }, 400);
    }

    // This query intentionally uses the caller JWT. Supabase RLS is the source
    // of truth for whether this user is allowed to pay this invoice.
    const { data: invoice, error: invoiceError } = await userClient
      .from("invoices")
      .select("id, company_id, invoice_number, amount, currency, status")
      .eq("id", invoiceId)
      .maybeSingle<InvoiceRow>();

    if (invoiceError) return json({ error: "Invoice could not be loaded" }, 400);
    if (!invoice) return json({ error: "Invoice was not found" }, 404);
    if (invoice.status === "paid") return json({ error: "Invoice is already paid" }, 409);
    if (invoice.status === "cancelled" || invoice.status === "refunded") {
      return json({ error: "This invoice cannot be paid" }, 409);
    }

    const [{ data: settings }, { data: recordedPayments }, { data: activeCheckout }] =
      await Promise.all([
        adminClient
          .from("payment_settings")
          .select(
            "crypto_enabled, crypto_test_mode, default_pay_currency, client_pays_provider_fee, client_fee_percent",
          )
          .eq("company_id", invoice.company_id)
          .maybeSingle<PaymentSettingsRow>(),
        adminClient.from("payments").select("amount").eq("invoice_id", invoice.id),
        adminClient
          .from("crypto_payments")
          .select(
            "provider_invoice_id, invoice_url, pay_currency, status, price_amount, price_currency, created_at",
          )
          .eq("invoice_id", invoice.id)
          .eq("provider", "nowpayments")
          .not("invoice_url", "is", null)
          .order("created_at", { ascending: false })
          .limit(1)
          .maybeSingle(),
      ]);

    if (settings?.crypto_enabled === false) {
      return json({ error: "Crypto payments are disabled" }, 403);
    }

    const paidAmount = (recordedPayments ?? []).reduce(
      (sum, row) => sum + toNumber(row.amount, 0),
      0,
    );
    const remainingAmount = roundMoney(toNumber(invoice.amount, 0) - paidAmount);
    if (remainingAmount <= 0) return json({ error: "Invoice is already paid" }, 409);

    const activeStatus = cleanString(activeCheckout?.status).toLowerCase();
    const activeCreatedAt = Date.parse(cleanString(activeCheckout?.created_at));
    const activeIsFresh = Number.isFinite(activeCreatedAt) &&
      Date.now() - activeCreatedAt < 30 * 60 * 1000;
    if (
      activeCheckout?.invoice_url &&
      activeIsFresh &&
      !["failed", "expired", "refunded"].includes(activeStatus)
    ) {
      return json({
        invoice_url: activeCheckout.invoice_url,
        provider_invoice_id: activeCheckout.provider_invoice_id,
        pay_currency: activeCheckout.pay_currency,
        status: activeStatus || "invoice_created",
        price_amount: toNumber(activeCheckout.price_amount, remainingAmount),
        price_currency: activeCheckout.price_currency || invoice.currency,
        fee_percent: toNumber(settings?.client_fee_percent, 1),
        test_mode: resolveTestMode(settings),
        reused: true,
      });
    }

    const testMode = resolveTestMode(settings);
    const payCurrency = requestedPayCurrency ||
      cleanString(settings?.default_pay_currency).toLowerCase() ||
      cleanString(Deno.env.get("NOWPAYMENTS_DEFAULT_PAY_CURRENCY")).toLowerCase() ||
      "usdttrc20";
    const clientPaysProviderFee = settings?.client_pays_provider_fee ?? true;
    const feePercent = toNumber(settings?.client_fee_percent, 1);
    const apiBase = testMode
      ? "https://api-sandbox.nowpayments.io/v1"
      : "https://api.nowpayments.io/v1";
    const priceCurrency = invoice.currency.toLowerCase();
    const preflight = await loadNowPaymentsPreflight({
      apiBase,
      amount: remainingAmount,
      priceCurrency,
      payCurrency,
      isFixedRate: true,
      isFeePaidByUser: clientPaysProviderFee,
    });
    if (!preflight.ok) {
      return json(
        {
          error: preflight.message,
          provider_status: preflight.providerStatus,
        },
        preflight.providerStatus && preflight.providerStatus >= 500 ? 502 : 400,
      );
    }

    const nowPaymentsResponse = await fetch(`${apiBase}/invoice`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-api-key": requiredEnv("NOWPAYMENTS_API_KEY"),
      },
      body: JSON.stringify({
        price_amount: remainingAmount,
        price_currency: priceCurrency,
        pay_currency: payCurrency,
        ipn_callback_url: `${supabaseUrl}/functions/v1/nowpayments-ipn`,
        order_id: invoice.id,
        order_description: `Kurchu invoice ${invoice.invoice_number}`,
        success_url: withInvoiceId(
          Deno.env.get("KURCHU_PAYMENT_SUCCESS_URL") ??
            "kurchu://app/payments/crypto/success",
          invoice.id,
        ),
        cancel_url: withInvoiceId(
          Deno.env.get("KURCHU_PAYMENT_CANCEL_URL") ??
            "kurchu://app/payments/crypto/cancel",
          invoice.id,
        ),
        partially_paid_url: withInvoiceId(
          Deno.env.get("KURCHU_PAYMENT_PARTIAL_URL") ??
            "kurchu://app/payments/crypto/success",
          invoice.id,
        ),
        is_fixed_rate: true,
        is_fee_paid_by_user: clientPaysProviderFee,
      }),
    });

    const nowPaymentsData = await readJson(nowPaymentsResponse);
    if (!nowPaymentsResponse.ok) {
      console.error("NOWPayments invoice error", nowPaymentsResponse.status, nowPaymentsData);
      return json(
        {
          error: providerMessage(nowPaymentsData) ||
            "NOWPayments invoice could not be created",
          provider_status: nowPaymentsResponse.status,
        },
        nowPaymentsResponse.status >= 500 ? 502 : 400,
      );
    }

    const providerInvoiceId = cleanString(nowPaymentsData.id);
    const invoiceUrl = cleanString(nowPaymentsData.invoice_url);
    if (!providerInvoiceId || !invoiceUrl) {
      return json({ error: "NOWPayments returned an incomplete checkout" }, 502);
    }

    const { error: upsertError } = await adminClient.from("crypto_payments").upsert(
      {
        company_id: invoice.company_id,
        invoice_id: invoice.id,
        provider: "nowpayments",
        order_id: invoice.id,
        provider_invoice_id: providerInvoiceId,
        provider_payment_id: null,
        price_amount: remainingAmount,
        price_currency: invoice.currency.toUpperCase(),
        pay_currency: payCurrency,
        pay_amount: null,
        actually_paid: null,
        pay_address: null,
        status: "invoice_created",
        invoice_url: invoiceUrl,
        raw_create_response: nowPaymentsData,
        raw_ipn_payload: null,
        last_ipn_signature: null,
        is_fee_paid_by_user: clientPaysProviderFee,
        fee_percent: feePercent,
        created_by: user.id,
        completed_at: null,
        last_event_at: null,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      },
      { onConflict: "provider,invoice_id,order_id" },
    );
    if (upsertError) {
      console.error("crypto_payments upsert failed", upsertError);
      return json({ error: "Payment record could not be saved" }, 500);
    }

    const { error: invoiceUpdateError } = await adminClient.from("invoices").update({
      payment_method: "crypto_nowpayments",
      crypto_payment_status: "invoice_created",
      nowpayments_invoice_id: providerInvoiceId,
      nowpayments_payment_id: null,
      nowpayments_pay_currency: payCurrency,
      nowpayments_pay_amount: null,
      nowpayments_pay_address: null,
      nowpayments_invoice_url: invoiceUrl,
      nowpayments_order_id: invoice.id,
      nowpayments_created_at: new Date().toISOString(),
      payment_fee_percent: feePercent,
      status: "payment_pending",
    }).eq("id", invoice.id);
    if (invoiceUpdateError) console.error("Invoice payment state update failed", invoiceUpdateError);

    return json({
      invoice_url: invoiceUrl,
      provider_invoice_id: providerInvoiceId,
      pay_currency: payCurrency,
      status: "invoice_created",
      price_amount: remainingAmount,
      price_currency: invoice.currency.toUpperCase(),
      min_amount: preflight.minAmount,
      estimated_pay_amount: preflight.estimatedPayAmount,
      fee_percent: feePercent,
      test_mode: testMode,
      reused: false,
    });
  } catch (error) {
    console.error("create-nowpayments-invoice failed", error);
    return json({ error: readableError(error) }, 500);
  }
});

function resolveTestMode(settings: PaymentSettingsRow | null): boolean {
  const envValue = cleanString(Deno.env.get("NOWPAYMENTS_TESTING_MODE")).toLowerCase();
  if (envValue === "true") return true;
  if (envValue === "false") return false;
  return settings?.crypto_test_mode ?? true;
}

type PreflightResult = {
  ok: boolean;
  message?: string;
  providerStatus?: number;
  minAmount?: number | null;
  estimatedPayAmount?: number | null;
};

async function loadNowPaymentsPreflight({
  apiBase,
  amount,
  priceCurrency,
  payCurrency,
  isFixedRate,
  isFeePaidByUser,
}: {
  apiBase: string;
  amount: number;
  priceCurrency: string;
  payCurrency: string;
  isFixedRate: boolean;
  isFeePaidByUser: boolean;
}): Promise<PreflightResult> {
  const apiKey = requiredEnv("NOWPAYMENTS_API_KEY");
  const minUrl = new URL(`${apiBase}/min-amount`);
  minUrl.searchParams.set("currency_from", priceCurrency);
  minUrl.searchParams.set("currency_to", payCurrency);
  minUrl.searchParams.set("fiat_equivalent", priceCurrency);
  minUrl.searchParams.set("is_fixed_rate", String(isFixedRate));
  minUrl.searchParams.set("is_fee_paid_by_user", String(isFeePaidByUser));

  const minResponse = await fetch(minUrl, { headers: { "x-api-key": apiKey } });
  const minData = await readJson(minResponse);
  if (!minResponse.ok) {
    console.error("NOWPayments min amount error", minResponse.status, minData);
    return {
      ok: false,
      providerStatus: minResponse.status,
      message: providerMessage(minData) ||
        "NOWPayments minimum amount check failed.",
    };
  }

  const minAmount = toNullableNumber(
    minData.min_amount ?? minData.minAmount ?? minData.amount,
  );
  if (minAmount !== null && amount < minAmount) {
    return {
      ok: false,
      providerStatus: 400,
      minAmount,
      message:
        `Invoice amount is below NOWPayments minimum for ${payCurrency.toUpperCase()}. Minimum is ${minAmount} ${priceCurrency.toUpperCase()}.`,
    };
  }

  const estimateUrl = new URL(`${apiBase}/estimate`);
  estimateUrl.searchParams.set("amount", String(amount));
  estimateUrl.searchParams.set("currency_from", priceCurrency);
  estimateUrl.searchParams.set("currency_to", payCurrency);
  const estimateResponse = await fetch(estimateUrl, { headers: { "x-api-key": apiKey } });
  const estimateData = await readJson(estimateResponse);
  if (!estimateResponse.ok) {
    console.error("NOWPayments estimate error", estimateResponse.status, estimateData);
    return {
      ok: false,
      providerStatus: estimateResponse.status,
      minAmount,
      message: providerMessage(estimateData) ||
        "NOWPayments payment estimate could not be loaded.",
    };
  }

  return {
    ok: true,
    minAmount,
    estimatedPayAmount: toNullableNumber(
      estimateData.estimated_amount ??
        estimateData.estimatedAmount ??
        estimateData.amount_to ??
        estimateData.pay_amount,
    ),
  };
}

async function readJson(response: Response): Promise<Record<string, unknown>> {
  const text = await response.text();
  if (!text) return {};
  try {
    return JSON.parse(text);
  } catch (_) {
    return { message: text.slice(0, 300) };
  }
}

function providerMessage(value: Record<string, unknown>): string {
  const message = cleanString(value.message || value.error);
  return message.length <= 200 ? message : message.slice(0, 200);
}

function cleanString(value: unknown): string {
  if (typeof value === "string") return value.trim();
  if (typeof value === "number" && Number.isFinite(value)) return String(value);
  return "";
}

function toNumber(value: unknown, fallback: number): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return fallback;
}

function toNullableNumber(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return null;
}

function roundMoney(value: number): number {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

function withInvoiceId(baseUrl: string, invoiceId: string): string {
  try {
    const url = new URL(baseUrl);
    url.searchParams.set("invoice_id", invoiceId);
    return url.toString();
  } catch (_) {
    return baseUrl;
  }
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
