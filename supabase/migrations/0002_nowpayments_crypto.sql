-- Kurchu V1 crypto payment layer for NOWPayments.
-- Run after 0001_initial_kurchu_schema.sql.

alter table public.invoices
  add column if not exists payment_method text,
  add column if not exists crypto_payment_status text,
  add column if not exists nowpayments_invoice_id text,
  add column if not exists nowpayments_payment_id text,
  add column if not exists nowpayments_purchase_id text,
  add column if not exists nowpayments_pay_currency text,
  add column if not exists nowpayments_pay_amount numeric(24,12),
  add column if not exists nowpayments_pay_address text,
  add column if not exists nowpayments_invoice_url text,
  add column if not exists nowpayments_order_id text,
  add column if not exists nowpayments_created_at timestamptz,
  add column if not exists payment_fee_percent numeric(5,2);

update public.currencies
set symbol = case code
  when 'GBP' then 'GBP'
  when 'EUR' then 'EUR'
  else symbol
end
where code in ('GBP', 'EUR');

create table if not exists public.payment_settings (
  company_id uuid primary key references public.companies(id) on delete cascade,
  crypto_enabled boolean not null default true,
  crypto_provider text not null default 'nowpayments',
  crypto_test_mode boolean not null default true,
  default_pay_currency text not null default 'usdttrc20',
  client_pays_provider_fee boolean not null default true,
  client_fee_percent numeric(5,2) not null default 1.00,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into public.payment_settings (
  company_id,
  crypto_enabled,
  crypto_provider,
  crypto_test_mode,
  default_pay_currency,
  client_pays_provider_fee,
  client_fee_percent
)
select
  id,
  true,
  'nowpayments',
  true,
  'usdttrc20',
  true,
  1.00
from public.companies
where slug = 'kurchu'
on conflict (company_id) do update
set crypto_enabled = excluded.crypto_enabled,
    crypto_provider = excluded.crypto_provider,
    crypto_test_mode = excluded.crypto_test_mode,
    default_pay_currency = excluded.default_pay_currency,
    client_pays_provider_fee = excluded.client_pays_provider_fee,
    client_fee_percent = excluded.client_fee_percent,
    updated_at = now();

create table if not exists public.crypto_payments (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  provider text not null default 'nowpayments',
  order_id text not null,
  provider_invoice_id text,
  provider_payment_id text,
  purchase_id text,
  price_amount numeric(12,2) not null,
  price_currency text not null references public.currencies(code),
  pay_currency text,
  pay_amount numeric(24,12),
  actually_paid numeric(24,12),
  pay_address text,
  outcome_amount numeric(24,12),
  outcome_currency text,
  status text not null default 'invoice_created',
  invoice_url text,
  raw_create_response jsonb,
  raw_ipn_payload jsonb,
  last_ipn_signature text,
  is_fee_paid_by_user boolean not null default true,
  fee_percent numeric(5,2) not null default 1.00,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, invoice_id, order_id),
  unique (provider, provider_invoice_id),
  unique (provider, provider_payment_id)
);

create table if not exists public.crypto_payment_events (
  id uuid primary key default gen_random_uuid(),
  crypto_payment_id uuid references public.crypto_payments(id) on delete set null,
  invoice_id uuid references public.invoices(id) on delete set null,
  provider text not null default 'nowpayments',
  provider_invoice_id text,
  provider_payment_id text,
  status text,
  signature text,
  payload jsonb not null,
  received_at timestamptz not null default now()
);

create index if not exists idx_crypto_payments_invoice on public.crypto_payments(invoice_id);
create index if not exists idx_crypto_payments_company_status on public.crypto_payments(company_id, status);
create index if not exists idx_crypto_payments_provider_invoice on public.crypto_payments(provider, provider_invoice_id);
create index if not exists idx_crypto_payments_provider_payment on public.crypto_payments(provider, provider_payment_id);
create index if not exists idx_crypto_payment_events_invoice on public.crypto_payment_events(invoice_id, received_at desc);
create index if not exists idx_crypto_payment_events_provider_payment on public.crypto_payment_events(provider, provider_payment_id);

drop trigger if exists touch_payment_settings_updated_at on public.payment_settings;
create trigger touch_payment_settings_updated_at
before update on public.payment_settings
for each row execute function public.touch_updated_at();

drop trigger if exists touch_crypto_payments_updated_at on public.crypto_payments;
create trigger touch_crypto_payments_updated_at
before update on public.crypto_payments
for each row execute function public.touch_updated_at();

alter table public.payment_settings enable row level security;
alter table public.crypto_payments enable row level security;
alter table public.crypto_payment_events enable row level security;

do $$
declare
  policy_record record;
begin
  for policy_record in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'payment_settings',
        'crypto_payments',
        'crypto_payment_events'
      )
  loop
    execute format(
      'drop policy if exists %I on %I.%I',
      policy_record.policyname,
      policy_record.schemaname,
      policy_record.tablename
    );
  end loop;
end $$;

create policy "Payment settings readable by company users"
on public.payment_settings for select
to authenticated
using (company_id = public.current_company_id());

create policy "Admins manage payment settings"
on public.payment_settings for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Crypto payments visible through invoices"
on public.crypto_payments for select
to authenticated
using (
  exists (
    select 1 from public.invoices i
    left join public.clients c on c.id = i.client_id
    where i.id = crypto_payments.invoice_id
      and (
        (i.company_id = public.current_company_id() and public.is_admin())
        or c.profile_id = auth.uid()
      )
  )
);

create policy "Admins manage crypto payments"
on public.crypto_payments for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Admins read crypto payment events"
on public.crypto_payment_events for select
to authenticated
using (public.is_admin());

select
  'Kurchu NOWPayments crypto layer ready' as status,
  'Default pay currency is usdttrc20 and client fee percent is 1.00' as note;
