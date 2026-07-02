# Kurchu Advanced Phases Remote Setup

This repo now contains the app code, database migrations, and Edge Functions for the Phase 21-30 production pass. These steps still need to be applied in the Supabase/Firebase dashboards.

## 1. Run Migrations

In Supabase SQL Editor, run these after the existing migrations:

1. `supabase/migrations/0011_production_hardening.sql`
2. `supabase/migrations/0012_push_storage_ai_release.sql`

These add realtime publication coverage, notification devices, audit logs, login history, push dispatch jobs, storage RLS policies, and AI draft content storage.

## 2. Deploy Edge Functions

```powershell
supabase functions deploy ai-assistant --project-ref qbgsrhurzxuzliuskxqk
supabase functions deploy generate-proposal-draft --project-ref qbgsrhurzxuzliuskxqk
supabase functions deploy dispatch-notifications --project-ref qbgsrhurzxuzliuskxqk --no-verify-jwt
supabase functions deploy create-nowpayments-invoice --project-ref qbgsrhurzxuzliuskxqk
supabase functions deploy nowpayments-ipn --project-ref qbgsrhurzxuzliuskxqk --no-verify-jwt
```

## 3. Required Secrets

```powershell
supabase secrets set `
  OPENAI_API_KEY="your_openai_key" `
  OPENAI_MODEL="gpt-4o-mini" `
  FIREBASE_SERVICE_ACCOUNT_JSON='{"project_id":"...","client_email":"...","private_key":"-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"}' `
  KURCHU_DISPATCH_SECRET="long_random_secret" `
  NOWPAYMENTS_API_KEY="your_nowpayments_key" `
  NOWPAYMENTS_IPN_SECRET="your_nowpayments_ipn_secret" `
  NOWPAYMENTS_DEFAULT_PAY_CURRENCY="usdttrc20" `
  NOWPAYMENTS_TESTING_MODE="true" `
  KURCHU_PAYMENT_SUCCESS_URL="https://kurchu.app/payments/crypto/success" `
  KURCHU_PAYMENT_CANCEL_URL="https://kurchu.app/payments/crypto/cancel" `
  --project-ref qbgsrhurzxuzliuskxqk
```

## 4. Push Dispatch Schedule

Create a scheduled job or external cron that POSTs to:

```text
https://qbgsrhurzxuzliuskxqk.supabase.co/functions/v1/dispatch-notifications
```

Header:

```text
x-kurchu-dispatch-secret: <KURCHU_DISPATCH_SECRET>
```

Every 1 minute is enough for internal testing.

## 5. Android Firebase Setup

For real push notifications, add Firebase Android config before production testing:

1. Create/select the Firebase project.
2. Register Android package `com.kurchu.kurchu_app`.
3. Download `google-services.json`.
4. Place it at `android/app/google-services.json`.
5. Run `flutterfire configure` or add the Google Services Gradle plugin once the file exists.

The current app handles missing Firebase config gracefully, so builds still work before this step.
