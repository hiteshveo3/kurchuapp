# Kurchu NOWPayments Setup

The payment backend is deployed on Supabase project
`qbgsrhurzxuzliuskxqk`.

## Deployed components

- `create-nowpayments-invoice`: authenticated checkout creation
- `nowpayments-ipn`: public webhook with SHA-512 signature verification
- `refresh-nowpayments-payment`: authenticated provider status refresh
- `0017_nowpayments_production_hardening.sql`: atomic and idempotent payment processing

The IPN callback URL is:

```text
https://qbgsrhurzxuzliuskxqk.supabase.co/functions/v1/nowpayments-ipn
```

## Required secrets

Set secrets directly with the Supabase CLI or dashboard. Never put them in
Flutter source code, an APK, a commit, or app preferences.

```powershell
supabase secrets set --project-ref qbgsrhurzxuzliuskxqk `
  NOWPAYMENTS_API_KEY="environment-specific-key" `
  NOWPAYMENTS_IPN_SECRET="environment-specific-ipn-secret" `
  NOWPAYMENTS_TESTING_MODE="true" `
  NOWPAYMENTS_DEFAULT_PAY_CURRENCY="usdttrc20" `
  KURCHU_PAYMENT_SUCCESS_URL="kurchu://app/payments/crypto/success" `
  KURCHU_PAYMENT_CANCEL_URL="kurchu://app/payments/crypto/cancel"
```

Supabase automatically provides `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and
`SUPABASE_SERVICE_ROLE_KEY` to Edge Functions.

## Sandbox and production

NOWPayments sandbox and production API keys are not interchangeable.

- Sandbox: use a key created in the NOWPayments sandbox account and set
  `NOWPAYMENTS_TESTING_MODE=true`.
- Production: rotate to a private production API key and IPN secret, then set
  `NOWPAYMENTS_TESTING_MODE=false`.

Never make the backend automatically fall back from sandbox to production. A
bad sandbox key must fail safely instead of creating an unexpected live charge.

## Payment lifecycle

1. The authenticated customer opens an invoice and creates checkout.
2. The Edge Function verifies invoice access using RLS and charges only the
   unpaid invoice balance.
3. NOWPayments hosts the crypto checkout. The API key stays server-side.
4. NOWPayments sends signed IPN events to Supabase.
5. A database function processes each event atomically and idempotently.
6. `confirmed` or `finished` records one provider payment, marks the invoice
   paid, and creates customer/admin notifications.
7. The app polls saved state and can securely refresh from NOWPayments after it
   resumes from checkout.

## Go-live checks

1. Rotate any API key or IPN secret that has been shared in chat or logs.
2. Confirm the production key returns HTTP 200 from `/v1/currencies`.
3. Set production secrets and disable testing mode.
4. Pay a low-value real invoice from a customer account.
5. Verify `crypto_payments`, `crypto_payment_events`, `payments`, `invoices`,
   and `notifications` update once without duplicates.
6. Verify the app return link opens the matching invoice.
