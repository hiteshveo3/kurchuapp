import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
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
    const proposalId = cleanString(body.proposal_id);
    if (!proposalId) return json({ error: "proposal_id is required" }, 400);

    const profile = await loadProfile(adminClient, user.id);
    if (!profile?.company_id) return json({ error: "Profile not found" }, 403);

    const { data: proposal, error: proposalError } = await adminClient
      .from("proposals")
      .select("*, leads(name, company_name), clients(name, company_name)")
      .eq("id", proposalId)
      .maybeSingle<Record<string, unknown>>();

    if (proposalError) return json({ error: "Proposal could not be loaded" }, 400);
    if (!proposal) return json({ error: "Proposal was not found" }, 404);
    if (cleanString(proposal.company_id) !== profile.company_id) {
      return json({ error: "Proposal is outside your company" }, 403);
    }

    const pdfBytes = makeProposalPdf(proposal);
    const storagePath = `${profile.company_id}/proposals/${proposalId}.pdf`;
    const { error: uploadError } = await adminClient.storage
      .from("documents")
      .upload(storagePath, pdfBytes, {
        contentType: "application/pdf",
        upsert: true,
      });
    if (uploadError) return json({ error: uploadError.message }, 500);

    const { data: signed, error: signedError } = await adminClient.storage
      .from("documents")
      .createSignedUrl(storagePath, 60 * 60);
    if (signedError || !signed?.signedUrl) {
      return json({ error: "PDF link could not be created" }, 500);
    }

    await adminClient
      .from("proposals")
      .update({
        pdf_url: signed.signedUrl,
        updated_at: new Date().toISOString(),
      })
      .eq("id", proposalId);

    return json({ pdf_url: signed.signedUrl, storage_path: storagePath });
  } catch (error) {
    return json({ error: readableError(error) }, 500);
  }
});

async function loadProfile(
  adminClient: ReturnType<typeof createClient>,
  userId: string,
): Promise<{ company_id: string } | null> {
  const { data } = await adminClient
    .from("profiles")
    .select("company_id")
    .eq("id", userId)
    .maybeSingle<{ company_id: string }>();
  return data ?? null;
}

function makeProposalPdf(proposal: Record<string, unknown>): Uint8Array {
  const audience = nestedName(proposal.clients) || nestedName(proposal.leads) ||
    "Customer";
  const lines = [
    "Kurchu Proposal",
    cleanString(proposal.title) || "Proposal",
    `Prepared for: ${audience}`,
    `Service: ${cleanString(proposal.service_name) || "Service"}`,
    `Package: ${cleanString(proposal.package_name) || "Custom"}`,
    `Investment: ${cleanString(proposal.currency) || "USD"} ${cleanString(proposal.price) || "0"}`,
    "",
    "Scope",
    cleanString(proposal.scope) || "Scope will be confirmed during kickoff.",
    "",
    "Timeline",
    cleanString(proposal.timeline) || "Milestone-based delivery.",
    "",
    "Terms",
    cleanString(proposal.terms) ||
      "Payment terms will be confirmed before work begins.",
    "",
    "Notes",
    cleanString(proposal.notes) || "Reviewed proposal document.",
  ].flatMap(wrapLine);

  const content = [
    "BT",
    "/F1 16 Tf",
    "50 780 Td",
    ...lines.slice(0, 36).map((line, index) => {
      const leading = index === 0 ? "" : "0 -20 Td ";
      return `${leading}(${pdfText(line)}) Tj`;
    }),
    "ET",
  ].join("\n");

  return buildPdf(content);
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

function nestedName(value: unknown): string {
  if (!value || typeof value !== "object") return "";
  const map = value as Record<string, unknown>;
  return cleanString(map.company_name) || cleanString(map.name);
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
