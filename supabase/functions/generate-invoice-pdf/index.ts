import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type Profile = {
  id: string;
  company_id: string;
  role: string;
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Missing authorization header" }, 401);

    const supabaseUrl = requiredEnv("SUPABASE_URL");
    const anonKey = requiredEnv("SUPABASE_ANON_KEY");
    const serviceRoleKey = requiredEnv("SUPABASE_SERVICE_ROLE_KEY");
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();
    if (userError || !user) return json({ error: "Invalid session" }, 401);

    const body = await req.json().catch(() => ({}));
    const invoiceId = cleanString(body.invoice_id);
    if (!isUuid(invoiceId)) {
      return json({ error: "A valid invoice_id is required" }, 400);
    }

    const profile = await loadProfile(adminClient, user.id);
    if (!profile?.company_id) return json({ error: "Profile not found" }, 403);

    const invoice = await loadInvoice(adminClient, invoiceId);
    if (!invoice) return json({ error: "Invoice was not found" }, 404);
    if (!canReadInvoice(profile, invoice, user.id)) {
      return json({ error: "Invoice is outside your access" }, 403);
    }

    const pdfBytes = makeInvoicePdf(invoice);
    const storagePath = `${profile.company_id}/invoices/${invoiceId}.pdf`;
    const { error: uploadError } = await adminClient.storage
      .from("documents")
      .upload(storagePath, pdfBytes, {
        contentType: "application/pdf",
        upsert: true,
      });
    if (uploadError) return json({ error: uploadError.message }, 500);

    const signed = await signedUrl(adminClient, storagePath);
    await adminClient
      .from("invoices")
      .update({
        pdf_url: signed,
        pdf_storage_path: storagePath,
        updated_at: new Date().toISOString(),
      })
      .eq("id", invoiceId);

    await audit(adminClient, profile, "invoice.pdf_generated", "invoices", invoiceId);

    return json({ pdf_url: signed, storage_path: storagePath });
  } catch (error) {
    return json({ error: readableError(error) }, 500);
  }
});

async function loadProfile(
  adminClient: ReturnType<typeof createClient>,
  userId: string,
): Promise<Profile | null> {
  const { data } = await adminClient
    .from("profiles")
    .select("id, company_id, role")
    .eq("id", userId)
    .maybeSingle<Profile>();
  return data ?? null;
}

async function loadInvoice(
  adminClient: ReturnType<typeof createClient>,
  invoiceId: string,
): Promise<Record<string, unknown> | null> {
  const { data, error } = await adminClient
    .from("invoices")
    .select(
      "*, clients(id, profile_id, name, company_name, email, country), projects(name)",
    )
    .eq("id", invoiceId)
    .maybeSingle<Record<string, unknown>>();
  if (error) throw new Error(error.message);
  return data ?? null;
}

function canReadInvoice(
  profile: Profile,
  invoice: Record<string, unknown>,
  userId: string,
): boolean {
  if (cleanString(invoice.company_id) !== profile.company_id) return false;
  if (profile.role !== "client") return true;
  const client = objectValue(invoice.clients);
  return cleanString(client.profile_id) === userId;
}

function makeInvoicePdf(invoice: Record<string, unknown>): Uint8Array {
  const client = objectValue(invoice.clients);
  const project = objectValue(invoice.projects);
  const currency = cleanString(invoice.currency) || "USD";
  const items = invoiceItems(invoice);
  const subtotal = numberValue(invoice.subtotal, sumItems(items));
  const discount = numberValue(invoice.discount, 0);
  const tax = numberValue(invoice.tax, 0);
  const total = numberValue(invoice.amount ?? invoice.total, subtotal - discount + tax);
  const paid = 0;
  const dueDate = cleanString(invoice.due_date) || "No due date";
  const lines = [
    "Kurchu Invoice",
    cleanString(invoice.invoice_number) || "Invoice",
    `Status: ${cleanString(invoice.status) || "draft"}`,
    `Issued: ${dateOnly(cleanString(invoice.created_at))}`,
    `Due: ${dateOnly(dueDate)}`,
    "",
    "Bill To",
    cleanString(client.company_name) || cleanString(client.name) || "Customer",
    cleanString(client.email),
    cleanString(client.country),
    cleanString(project.name) ? `Project: ${cleanString(project.name)}` : "",
    "",
    "Services",
    ...items.flatMap((item) => [
      `${item.name} x ${formatNumber(item.quantity)} - ${currency} ${formatMoney(item.total)}`,
    ]),
    "",
    `Subtotal: ${currency} ${formatMoney(subtotal)}`,
    `Discount: ${currency} ${formatMoney(discount)}`,
    `Tax: ${currency} ${formatMoney(tax)}`,
    `Paid: ${currency} ${formatMoney(paid)}`,
    `Total Due: ${currency} ${formatMoney(total)}`,
    "",
    "Notes",
    cleanString(invoice.notes) || "Thank you for choosing Kurchu.",
  ].filter((line) => line !== "").flatMap(wrapLine);

  const content = [
    "BT",
    "/F1 18 Tf",
    "50 780 Td",
    ...lines.slice(0, 42).map((line, index) => {
      const leading = index === 0 ? "" : "0 -17 Td ";
      return `${leading}(${pdfText(line)}) Tj`;
    }),
    "ET",
  ].join("\n");

  return buildPdf(content);
}

function invoiceItems(invoice: Record<string, unknown>) {
  const raw = invoice.items;
  if (Array.isArray(raw) && raw.length > 0) {
    return raw.map((item) => {
      const row = objectValue(item);
      const quantity = numberValue(row.quantity ?? row.qty, 1);
      const unitPrice = numberValue(row.unit_price ?? row.amount ?? row.price, 0);
      return {
        name: cleanString(row.name ?? row.title ?? row.service) || "Service",
        quantity,
        unitPrice,
        total: quantity * unitPrice,
      };
    });
  }

  const amount = numberValue(invoice.amount, 0);
  return [{ name: "Professional services", quantity: 1, unitPrice: amount, total: amount }];
}

function sumItems(items: Array<{ total: number }>): number {
  return items.reduce((sum, item) => sum + item.total, 0);
}

async function signedUrl(
  adminClient: ReturnType<typeof createClient>,
  storagePath: string,
): Promise<string> {
  const { data, error } = await adminClient.storage
    .from("documents")
    .createSignedUrl(storagePath, 60 * 60);
  if (error || !data?.signedUrl) throw new Error("PDF link could not be created");
  return data.signedUrl;
}

async function audit(
  adminClient: ReturnType<typeof createClient>,
  profile: Profile,
  action: string,
  entityTable: string,
  entityId: string,
): Promise<void> {
  await adminClient.from("audit_logs").insert({
    company_id: profile.company_id,
    actor_id: profile.id,
    action,
    entity_table: entityTable,
    entity_id: entityId,
  });
}

function buildPdf(content: string): Uint8Array {
  const encoder = new TextEncoder();
  const objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    `<< /Length ${encoder.encode(content).length} >>\nstream\n${content}\nendstream`,
  ];

  let pdf = "%PDF-1.4\n";
  const offsets = [0];
  for (let index = 0; index < objects.length; index++) {
    offsets.push(encoder.encode(pdf).length);
    pdf += `${index + 1} 0 obj\n${objects[index]}\nendobj\n`;
  }

  const xrefOffset = encoder.encode(pdf).length;
  pdf += `xref\n0 ${objects.length + 1}\n`;
  pdf += "0000000000 65535 f \n";
  for (let index = 1; index < offsets.length; index++) {
    pdf += `${String(offsets[index]).padStart(10, "0")} 00000 n \n`;
  }
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n`;
  pdf += `startxref\n${xrefOffset}\n%%EOF`;
  return encoder.encode(pdf);
}

function wrapLine(value: string): string[] {
  const text = ascii(value).replace(/\s+/g, " ").trim();
  if (!text) return [""];
  const chunks: string[] = [];
  for (let index = 0; index < text.length; index += 78) {
    chunks.push(text.slice(index, index + 78));
  }
  return chunks;
}

function objectValue(value: unknown): Record<string, unknown> {
  return value && typeof value === "object" ? value as Record<string, unknown> : {};
}

function pdfText(value: string): string {
  return ascii(value).replace(/[()\\]/g, (match) => `\\${match}`);
}

function ascii(value: string): string {
  return value.normalize("NFKD").replace(/[^\x20-\x7E]/g, "");
}

function cleanString(value: unknown): string {
  if (typeof value === "string") return value.trim();
  if (typeof value === "number" && Number.isFinite(value)) return String(value);
  return "";
}

function numberValue(value: unknown, fallback: number): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string") {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return fallback;
}

function formatMoney(value: number): string {
  return value.toFixed(2);
}

function formatNumber(value: number): string {
  return Number.isInteger(value) ? String(value) : value.toFixed(2);
}

function dateOnly(value: string): string {
  if (!value) return "";
  return value.includes("T") ? value.split("T")[0] : value;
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
