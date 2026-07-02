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
  full_name?: string;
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
    if (!["admin", "sales_agent"].includes(profile.role)) {
      return json({ error: "Only admin or sales can send invoices" }, 403);
    }

    const invoice = await loadInvoice(adminClient, invoiceId);
    if (!invoice) return json({ error: "Invoice was not found" }, 404);
    if (cleanString(invoice.company_id) !== profile.company_id) {
      return json({ error: "Invoice is outside your company" }, 403);
    }

    const pdf = await ensurePdf(adminClient, profile, invoice);
    const client = objectValue(invoice.clients);
    const clientProfileId = cleanString(client.profile_id);
    const clientEmail = cleanString(client.email);
    const now = new Date().toISOString();

    let emailSent = false;
    let emailSkippedReason = "";
    let emailError = "";
    if (clientEmail) {
      const emailResult = await sendEmailIfConfigured({
        to: clientEmail,
        invoice,
        pdfUrl: pdf.pdf_url,
      });
      emailSent = emailResult.sent;
      emailSkippedReason = emailResult.skippedReason;
      emailError = emailResult.error;
    } else {
      emailSkippedReason = "Client email is missing";
    }

    await adminClient
      .from("invoices")
      .update({
        status: cleanString(invoice.status) === "draft"
          ? "sent"
          : cleanString(invoice.status) || "sent",
        sent_at: now,
        last_sent_to: clientEmail || null,
        last_send_error: emailError || null,
        email_sent_at: emailSent ? now : null,
        pdf_url: pdf.pdf_url,
        pdf_storage_path: pdf.storage_path,
        updated_at: now,
      })
      .eq("id", invoiceId);

    if (clientProfileId) {
      await adminClient.from("notifications").insert({
        company_id: profile.company_id,
        recipient_id: clientProfileId,
        type: "invoice",
        title: "Invoice ready",
        body: `${cleanString(invoice.invoice_number) || "Invoice"} is ready for payment.`,
        route: `/invoices/${invoiceId}`,
      });
    }

    await adminClient.from("notifications").insert({
      company_id: profile.company_id,
      recipient_id: profile.id,
      type: "invoice",
      title: "Invoice sent",
      body: emailSent
        ? `${cleanString(invoice.invoice_number) || "Invoice"} was emailed to the client.`
        : `${cleanString(invoice.invoice_number) || "Invoice"} was sent in-app.`,
      route: `/invoices/${invoiceId}`,
    });

    await audit(adminClient, profile, "invoice.sent", "invoices", invoiceId, {
      email_sent: emailSent,
      email_skipped_reason: emailSkippedReason,
      email_error: emailError,
    });

    return json({
      ok: true,
      pdf_url: pdf.pdf_url,
      storage_path: pdf.storage_path,
      email_sent: emailSent,
      email_skipped_reason: emailSkippedReason,
      email_error: emailError,
    });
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
    .select("id, company_id, role, full_name")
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

async function ensurePdf(
  adminClient: ReturnType<typeof createClient>,
  profile: Profile,
  invoice: Record<string, unknown>,
): Promise<{ pdf_url: string; storage_path: string }> {
  const invoiceId = cleanString(invoice.id);
  const storagePath = `${profile.company_id}/invoices/${invoiceId}.pdf`;
  const pdfBytes = makeInvoicePdf(invoice);
  const { error: uploadError } = await adminClient.storage
    .from("documents")
    .upload(storagePath, pdfBytes, {
      contentType: "application/pdf",
      upsert: true,
    });
  if (uploadError) throw new Error(uploadError.message);
  const pdfUrl = await signedUrl(adminClient, storagePath);
  return { pdf_url: pdfUrl, storage_path: storagePath };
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

async function sendEmailIfConfigured(values: {
  to: string;
  invoice: Record<string, unknown>;
  pdfUrl: string;
}): Promise<{ sent: boolean; skippedReason: string; error: string }> {
  const apiKey = Deno.env.get("RESEND_API_KEY");
  if (!apiKey) {
    return {
      sent: false,
      skippedReason: "RESEND_API_KEY is not configured",
      error: "",
    };
  }

  const from = Deno.env.get("INVOICE_FROM_EMAIL") || "Kurchu <onboarding@resend.dev>";
  const invoiceNumber = cleanString(values.invoice.invoice_number) || "Invoice";
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from,
      to: values.to,
      subject: `${invoiceNumber} from Kurchu`,
      html: invoiceEmailHtml(invoiceNumber, values.pdfUrl),
    }),
  });

  if (!response.ok) {
    const text = await response.text().catch(() => "");
    return {
      sent: false,
      skippedReason: "",
      error: `Email provider rejected request: ${response.status} ${text}`.trim(),
    };
  }

  return { sent: true, skippedReason: "", error: "" };
}

function invoiceEmailHtml(invoiceNumber: string, pdfUrl: string): string {
  return `
    <div style="font-family: Arial, sans-serif; color: #111827; line-height: 1.5">
      <h2>${html(invoiceNumber)} is ready</h2>
      <p>Your Kurchu invoice is ready for review and payment.</p>
      <p>
        <a href="${html(pdfUrl)}" style="background:#0B63F6;color:white;padding:12px 16px;border-radius:6px;text-decoration:none;display:inline-block">
          Download invoice PDF
        </a>
      </p>
      <p style="color:#6B7280;font-size:13px">This link expires for security. Open Kurchu app if it expires.</p>
    </div>
  `;
}

async function audit(
  adminClient: ReturnType<typeof createClient>,
  profile: Profile,
  action: string,
  entityTable: string,
  entityId: string,
  metadata: Record<string, unknown>,
): Promise<void> {
  await adminClient.from("audit_logs").insert({
    company_id: profile.company_id,
    actor_id: profile.id,
    action,
    entity_table: entityTable,
    entity_id: entityId,
    metadata,
  });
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
  const lines = [
    "Kurchu Invoice",
    cleanString(invoice.invoice_number) || "Invoice",
    `Status: ${cleanString(invoice.status) || "draft"}`,
    `Issued: ${dateOnly(cleanString(invoice.created_at))}`,
    `Due: ${dateOnly(cleanString(invoice.due_date) || "No due date")}`,
    "",
    "Bill To",
    cleanString(client.company_name) || cleanString(client.name) || "Customer",
    cleanString(client.email),
    cleanString(client.country),
    cleanString(project.name) ? `Project: ${cleanString(project.name)}` : "",
    "",
    "Services",
    ...items.map((item) =>
      `${item.name} x ${formatNumber(item.quantity)} - ${currency} ${formatMoney(item.total)}`
    ),
    "",
    `Subtotal: ${currency} ${formatMoney(subtotal)}`,
    `Discount: ${currency} ${formatMoney(discount)}`,
    `Tax: ${currency} ${formatMoney(tax)}`,
    `Total: ${currency} ${formatMoney(total)}`,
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

function html(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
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
