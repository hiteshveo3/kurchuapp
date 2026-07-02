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
    const serviceName = cleanString(body.service_name);
    const packageName = cleanString(body.package_name);
    const partyName = cleanString(body.party_name);
    const partyType = cleanString(body.party_type);
    const serviceInterest = cleanString(body.service_interest);
    if (!serviceName) return json({ error: "service_name is required" }, 400);

    const profile = await loadProfile(adminClient, user.id);
    if (!profile?.company_id) return json({ error: "Profile not found" }, 403);

    const draft = await generateProposalDraft({
      serviceName,
      packageName,
      partyName,
      partyType,
      serviceInterest,
    });

    await adminClient.from("ai_pending_drafts").insert({
      company_id: profile.company_id,
      type: "proposal_draft",
      title: draft.title,
      route: "/proposals/new",
      status: "pending_review",
      created_by: user.id,
      content: draft,
    });

    await adminClient.from("ai_usage_events").insert({
      company_id: profile.company_id,
      profile_id: user.id,
      action_type: "proposal_draft",
      provider: draft.provider,
      model: draft.model,
      tokens_used: draft.tokens_used,
      status: "completed",
    });

    const { provider: _provider, model: _model, tokens_used: _tokens, ...result } =
      draft;
    return json(result);
  } catch (error) {
    return json({ error: readableError(error) }, 500);
  }
});

async function generateProposalDraft(values: {
  serviceName: string;
  packageName: string;
  partyName: string;
  partyType: string;
  serviceInterest: string;
}): Promise<Record<string, unknown> & {
  title: string;
  provider: string;
  model: string;
  tokens_used: number;
}> {
  const apiKey = Deno.env.get("OPENAI_API_KEY");
  const model = Deno.env.get("OPENAI_MODEL") ?? "gpt-4o-mini";
  const fallback = fallbackDraft(values);

  if (!apiKey) {
    return {
      ...fallback,
      provider: "fallback",
      model: "rule-based",
      tokens_used: estimateTokens(JSON.stringify(fallback)),
    };
  }

  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model,
      temperature: 0.25,
      response_format: { type: "json_object" },
      messages: [
        {
          role: "system",
          content:
            "Return only JSON for a proposal draft. It must be human-review only and must not imply the proposal has been sent.",
        },
        {
          role: "user",
          content: JSON.stringify(values),
        },
      ],
    }),
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    return {
      ...fallback,
      provider: "fallback",
      model: "rule-based",
      tokens_used: estimateTokens(JSON.stringify(fallback)),
    };
  }

  const content = cleanString(data?.choices?.[0]?.message?.content);
  const parsed = parseJsonObject(content);
  const draft = normalizeDraft(parsed, fallback);
  const usageTokens = Number(data?.usage?.total_tokens);
  return {
    ...draft,
    provider: "openai",
    model,
    tokens_used: Number.isFinite(usageTokens)
      ? usageTokens
      : estimateTokens(content),
  };
}

function fallbackDraft(values: {
  serviceName: string;
  packageName: string;
  partyName: string;
  partyType: string;
  serviceInterest: string;
}): Record<string, unknown> & { title: string } {
  const audience = values.partyName || "Client";
  const packageText = values.packageName || "Growth";
  return {
    title: `${values.serviceName} Proposal for ${audience}`,
    scope:
      `${packageText} package for ${values.serviceName}: discovery, implementation, review cycles, launch support, and handover.`,
    timeline: "Milestone-based delivery with weekly progress updates.",
    terms:
      "50% deposit to begin work. Remaining balance is due before final launch or handover.",
    notes:
      "AI generated draft. Review scope, timeline, and pricing before sending to the client.",
    service_interest: values.serviceInterest || values.serviceName,
    party_type: values.partyType || "client",
  };
}

function normalizeDraft(
  parsed: Record<string, unknown>,
  fallback: Record<string, unknown> & { title: string },
): Record<string, unknown> & { title: string } {
  return {
    title: cleanString(parsed.title) || fallback.title,
    scope: cleanString(parsed.scope) || fallback.scope,
    timeline: cleanString(parsed.timeline) || fallback.timeline,
    terms: cleanString(parsed.terms) || fallback.terms,
    notes:
      cleanString(parsed.notes) ||
      "AI generated draft. Review before sending.",
    ...(Number.isFinite(Number(parsed.price))
      ? { price: Number(parsed.price) }
      : {}),
  };
}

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

function parseJsonObject(value: string): Record<string, unknown> {
  try {
    const parsed = JSON.parse(value);
    return parsed && typeof parsed === "object"
      ? parsed as Record<string, unknown>
      : {};
  } catch (_) {
    return {};
  }
}

function estimateTokens(value: string): number {
  return Math.max(1, Math.round(value.trim().split(/\s+/).length * 1.4));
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
