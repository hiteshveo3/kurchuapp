import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type, x-nowpayments-sig",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const contentLength = Number(req.headers.get("content-length") ?? 0);
  if (contentLength > 1_000_000) return json({ error: "Payload too large" }, 413);

  const rawBody = await req.text();
  if (rawBody.length > 1_000_000) return json({ error: "Payload too large" }, 413);
  const signature = (req.headers.get("x-nowpayments-sig") ?? "").toLowerCase();
  if (!/^[0-9a-f]{128}$/.test(signature)) {
    return json({ error: "Missing or invalid IPN signature" }, 401);
  }

  try {
    const payload = JSON.parse(rawBody);
    if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
      return json({ error: "Invalid IPN payload" }, 400);
    }

    const expectedSignature = await hmacSha512Hex(
      JSON.stringify(sortKeys(payload)),
      requiredEnv("NOWPAYMENTS_IPN_SECRET"),
    );
    if (!timingSafeEqual(signature, expectedSignature)) {
      return json({ error: "Invalid IPN signature" }, 401);
    }

    const status = cleanString(payload.payment_status || payload.invoice_status || payload.status)
      .toLowerCase() || "unknown";
    const providerInvoiceId = cleanString(payload.invoice_id || payload.id);
    const providerPaymentId = cleanString(payload.payment_id);
    const orderId = cleanString(payload.order_id);
    if (!providerInvoiceId && !providerPaymentId && !orderId) {
      return json({ error: "IPN has no payment identifier" }, 400);
    }

    const eventKey = await sha256Hex([
      signature,
      providerInvoiceId,
      providerPaymentId,
      status,
      cleanString(payload.actually_paid),
      cleanString(payload.outcome_amount),
    ].join(":"));

    const adminClient = createClient(
      requiredEnv("SUPABASE_URL"),
      requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
      { auth: { persistSession: false } },
    );
    const { data, error } = await adminClient.rpc("process_nowpayments_ipn", {
      p_order_id: orderId,
      p_provider_invoice_id: providerInvoiceId,
      p_provider_payment_id: providerPaymentId,
      p_purchase_id: cleanString(payload.purchase_id),
      p_status: status,
      p_price_amount: toNullableNumber(payload.price_amount),
      p_price_currency: cleanString(payload.price_currency),
      p_pay_amount: toNullableNumber(payload.pay_amount),
      p_actually_paid: toNullableNumber(payload.actually_paid),
      p_pay_currency: cleanString(payload.pay_currency),
      p_pay_address: cleanString(payload.pay_address),
      p_outcome_amount: toNullableNumber(payload.outcome_amount),
      p_outcome_currency: cleanString(payload.outcome_currency),
      p_signature: signature,
      p_payload: payload,
      p_event_key: eventKey,
    });
    if (error) {
      console.error("NOWPayments IPN database processing failed", error);
      return json({ error: "Payment update could not be processed" }, 500);
    }

    return json(data ?? { ok: true });
  } catch (error) {
    console.error("nowpayments-ipn failed", error);
    return json({ error: readableError(error) }, 500);
  }
});

function sortKeys(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(sortKeys);
  if (value && typeof value === "object") {
    return Object.keys(value as Record<string, unknown>).sort().reduce<Record<string, unknown>>(
      (sorted, key) => {
        sorted[key] = sortKeys((value as Record<string, unknown>)[key]);
        return sorted;
      },
      {},
    );
  }
  return value;
}

async function hmacSha512Hex(message: string, secret: string): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-512" },
    false,
    ["sign"],
  );
  return bytesToHex(await crypto.subtle.sign("HMAC", key, encoder.encode(message)));
}

async function sha256Hex(message: string): Promise<string> {
  return bytesToHex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(message)));
}

function bytesToHex(value: ArrayBuffer): string {
  return Array.from(new Uint8Array(value))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

function timingSafeEqual(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let result = 0;
  for (let index = 0; index < left.length; index += 1) {
    result |= left.charCodeAt(index) ^ right.charCodeAt(index);
  }
  return result === 0;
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
