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
    const message = cleanString(body.message);
    const context = cleanString(body.context) || "Kurchu business operating system";
    if (!message) return json({ error: "message is required" }, 400);

    const profile = await loadProfile(adminClient, user.id);
    if (!profile?.company_id) return json({ error: "Profile not found" }, 403);

    const ai = await generateAssistantReply({ message, context });
    await adminClient.from("ai_usage_events").insert({
      company_id: profile.company_id,
      profile_id: user.id,
      action_type: "assistant_chat",
      provider: ai.provider,
      model: ai.model,
      tokens_used: ai.tokensUsed,
      status: "completed",
    });

    return json({
      reply: ai.reply,
      provider: ai.provider,
      model: ai.model,
      tokens_used: ai.tokensUsed,
    });
  } catch (error) {
    return json({ error: readableError(error) }, 500);
  }
});

async function generateAssistantReply(values: {
  message: string;
  context: string;
}): Promise<{
  reply: string;
  provider: string;
  model: string;
  tokensUsed: number;
}> {
  const apiKey = Deno.env.get("OPENAI_API_KEY");
  const model = Deno.env.get("OPENAI_MODEL") ?? "gpt-4o-mini";
  if (!apiKey) {
    const reply = fallbackReply(values.message);
    return {
      reply,
      provider: "fallback",
      model: "rule-based",
      tokensUsed: estimateTokens(values.message + reply),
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
      temperature: 0.3,
      messages: [
        {
          role: "system",
          content:
            "You are Kurchu's internal AI assistant. Draft helpful business operations guidance. Never send messages externally or claim that an action was performed.",
        },
        {
          role: "user",
          content: `Context: ${values.context}\n\nRequest: ${values.message}`,
        },
      ],
    }),
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    const reply = fallbackReply(values.message);
    return {
      reply,
      provider: "fallback",
      model: "rule-based",
      tokensUsed: estimateTokens(values.message + reply),
    };
  }

  const reply =
    cleanString(data?.choices?.[0]?.message?.content) ||
    fallbackReply(values.message);
  const usageTokens = Number(data?.usage?.total_tokens);
  return {
    reply,
    provider: "openai",
    model,
    tokensUsed: Number.isFinite(usageTokens)
      ? usageTokens
      : estimateTokens(values.message + reply),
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

function fallbackReply(prompt: string): string {
  const lower = prompt.toLowerCase();
  if (lower.includes("proposal")) {
    return "Draft a proposal outline, review pricing and scope, then save it as a draft for human approval before sending.";
  }
  if (lower.includes("lead")) {
    return "Score the lead by budget, urgency, fit, and last contact. Add the next follow-up date before assigning it.";
  }
  if (lower.includes("support") || lower.includes("ticket")) {
    return "Prepare a reply draft that confirms the issue, asks for missing evidence, and keeps the ticket in review until approved.";
  }
  return "I can help draft, summarize, and prioritize Kurchu work. Review the result before sending or applying it.";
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
