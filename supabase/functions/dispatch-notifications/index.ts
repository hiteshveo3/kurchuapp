import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

type DispatchRow = {
  id: string;
  notification_id: string;
  recipient_id: string;
  attempts: number;
  notifications?: {
    title?: string;
    body?: string;
    type?: string;
    route?: string | null;
  } | Array<{
    title?: string;
    body?: string;
    type?: string;
    route?: string | null;
  }>;
};

type DeviceRow = {
  id: string;
  fcm_token: string;
};

type FirebaseServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-kurchu-dispatch-secret",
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
    const dispatchSecret = requiredEnv("KURCHU_DISPATCH_SECRET");
    if (req.headers.get("x-kurchu-dispatch-secret") !== dispatchSecret) {
      return json({ error: "Unauthorized" }, 401);
    }

    const adminClient = createClient(
      requiredEnv("SUPABASE_URL"),
      requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
      { auth: { persistSession: false } },
    );
    const firebase = firebaseServiceAccount();
    const accessToken = await firebaseAccessToken(firebase);

    const { data: dispatches, error } = await adminClient
      .from("notification_dispatches")
      .select(
        "id, notification_id, recipient_id, attempts, notifications(title, body, type, route)",
      )
      .in("status", ["pending", "failed"])
      .lt("attempts", 5)
      .order("created_at", { ascending: true })
      .limit(50);

    if (error) return json({ error: "Dispatch queue could not load" }, 500);

    let sent = 0;
    let failed = 0;

    for (const dispatch of (dispatches ?? []) as DispatchRow[]) {
      const notification = notificationFromDispatch(dispatch);
      const { data: devices } = await adminClient
        .from("notification_devices")
        .select("id, fcm_token")
        .eq("profile_id", dispatch.recipient_id);

      if (!devices?.length) {
        failed++;
        await markFailed(adminClient, dispatch, "No FCM devices registered");
        continue;
      }

      const outcomes = await Promise.all(
        (devices as DeviceRow[]).map((device) =>
          sendFcmMessage({
            firebase,
            accessToken,
            token: device.fcm_token,
            notificationId: dispatch.notification_id,
            title: notification.title,
            body: notification.body,
            type: notification.type,
            route: notification.route,
          }),
        ),
      );

      const success = outcomes.find((outcome) => outcome.ok);
      if (success) {
        sent++;
        await adminClient
          .from("notification_dispatches")
          .update({
            status: "sent",
            attempts: dispatch.attempts + 1,
            provider_message_id: success.messageId ?? null,
            error: null,
            sent_at: new Date().toISOString(),
          })
          .eq("id", dispatch.id);
      } else {
        failed++;
        await markFailed(
          adminClient,
          dispatch,
          outcomes.map((outcome) => outcome.error).filter(Boolean).join("; ") ||
            "FCM send failed",
        );
      }
    }

    return json({ ok: true, sent, failed });
  } catch (error) {
    return json({ error: readableError(error) }, 500);
  }
});

async function sendFcmMessage(values: {
  firebase: FirebaseServiceAccount;
  accessToken: string;
  token: string;
  notificationId: string;
  title: string;
  body: string;
  type: string;
  route: string;
}): Promise<{ ok: boolean; messageId?: string; error?: string }> {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${values.firebase.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${values.accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: values.token,
          notification: {
            title: values.title,
            body: values.body,
          },
          data: {
            notification_id: values.notificationId,
            type: values.type,
            route: values.route,
          },
          android: {
            priority: "HIGH",
            notification: {
              channel_id: "kurchu_updates",
              click_action: "FLUTTER_NOTIFICATION_CLICK",
            },
          },
        },
      }),
    },
  );

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    return { ok: false, error: JSON.stringify(data) };
  }

  return {
    ok: true,
    messageId: typeof data?.name === "string" ? data.name : undefined,
  };
}

async function markFailed(
  adminClient: ReturnType<typeof createClient>,
  dispatch: DispatchRow,
  error: string,
): Promise<void> {
  await adminClient
    .from("notification_dispatches")
    .update({
      status: "failed",
      attempts: dispatch.attempts + 1,
      error: error.slice(0, 1000),
    })
    .eq("id", dispatch.id);
}

async function firebaseAccessToken(
  serviceAccount: FirebaseServiceAccount,
): Promise<string> {
  const assertion = await signedJwt(serviceAccount);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok || typeof data?.access_token !== "string") {
    throw new Error("Firebase access token could not be created");
  }
  return data.access_token;
}

async function signedJwt(
  serviceAccount: FirebaseServiceAccount,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64Url(
    JSON.stringify({
      iss: serviceAccount.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  return `${unsigned}.${base64UrlBytes(new Uint8Array(signature))}`;
}

function firebaseServiceAccount(): FirebaseServiceAccount {
  const raw = requiredEnv("FIREBASE_SERVICE_ACCOUNT_JSON");
  const parsed = JSON.parse(raw) as Partial<FirebaseServiceAccount>;
  if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
    throw new Error("FIREBASE_SERVICE_ACCOUNT_JSON is incomplete");
  }
  return {
    project_id: parsed.project_id,
    client_email: parsed.client_email,
    private_key: parsed.private_key.replace(/\\n/g, "\n"),
  };
}

function notificationFromDispatch(dispatch: DispatchRow): {
  title: string;
  body: string;
  type: string;
  route: string;
} {
  const joined = Array.isArray(dispatch.notifications)
    ? dispatch.notifications[0]
    : dispatch.notifications;
  return {
    title: joined?.title?.trim() || "Kurchu",
    body: joined?.body?.trim() || "You have a new update.",
    type: joined?.type?.trim() || "general",
    route: joined?.route?.trim() || "/notifications",
  };
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const base64 = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s+/g, "");
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index += 1) {
    bytes[index] = binary.charCodeAt(index);
  }
  return bytes.buffer;
}

function base64Url(value: string): string {
  return base64UrlBytes(new TextEncoder().encode(value));
}

function base64UrlBytes(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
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
