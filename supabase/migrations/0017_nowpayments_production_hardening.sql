-- Production-grade NOWPayments lifecycle: idempotent IPN processing,
-- provider references, fee tracking, and real payment notifications.

alter table public.payments
  add column if not exists transaction_reference text,
  add column if not exists proof_url text,
  add column if not exists provider text,
  add column if not exists provider_reference text,
  add column if not exists fee_amount numeric(12,2) not null default 0,
  add column if not exists net_amount numeric(12,2);

create unique index if not exists idx_payments_provider_reference
on public.payments(provider, provider_reference)
where provider is not null and provider_reference is not null;

alter table public.crypto_payments
  add column if not exists completed_at timestamptz,
  add column if not exists last_event_at timestamptz;

alter table public.crypto_payment_events
  add column if not exists event_key text,
  add column if not exists processed_at timestamptz;

create unique index if not exists idx_crypto_payment_events_event_key
on public.crypto_payment_events(event_key)
where event_key is not null;

create or replace function public.process_nowpayments_ipn(
  p_order_id text,
  p_provider_invoice_id text,
  p_provider_payment_id text,
  p_purchase_id text,
  p_status text,
  p_price_amount numeric,
  p_price_currency text,
  p_pay_amount numeric,
  p_actually_paid numeric,
  p_pay_currency text,
  p_pay_address text,
  p_outcome_amount numeric,
  p_outcome_currency text,
  p_signature text,
  p_payload jsonb,
  p_event_key text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  payment_row public.crypto_payments%rowtype;
  invoice_row public.invoices%rowtype;
  normalized_status text := lower(trim(coalesce(p_status, 'unknown')));
  event_inserted integer := 0;
  invoice_was_paid boolean := false;
  client_profile_id uuid;
begin
  if coalesce(trim(p_event_key), '') = '' then
    raise exception 'IPN event key is required';
  end if;

  select cp.* into payment_row
  from public.crypto_payments cp
  where cp.provider = 'nowpayments'
    and (
      (nullif(trim(p_provider_payment_id), '') is not null
        and cp.provider_payment_id = trim(p_provider_payment_id))
      or (nullif(trim(p_provider_invoice_id), '') is not null
        and cp.provider_invoice_id = trim(p_provider_invoice_id))
      or (nullif(trim(p_order_id), '') is not null
        and cp.order_id = trim(p_order_id))
    )
  order by
    case when cp.provider_payment_id = nullif(trim(p_provider_payment_id), '') then 0 else 1 end,
    cp.created_at desc
  limit 1
  for update;

  if payment_row.id is null
    and coalesce(p_order_id, '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
  then
    select i.* into invoice_row
    from public.invoices i
    where i.id = p_order_id::uuid
    for update;

    if invoice_row.id is not null then
      insert into public.crypto_payments (
        company_id,
        invoice_id,
        provider,
        order_id,
        provider_invoice_id,
        provider_payment_id,
        purchase_id,
        price_amount,
        price_currency,
        pay_currency,
        status
      ) values (
        invoice_row.company_id,
        invoice_row.id,
        'nowpayments',
        trim(p_order_id),
        nullif(trim(p_provider_invoice_id), ''),
        nullif(trim(p_provider_payment_id), ''),
        nullif(trim(p_purchase_id), ''),
        coalesce(p_price_amount, invoice_row.amount),
        upper(coalesce(nullif(trim(p_price_currency), ''), invoice_row.currency)),
        nullif(lower(trim(p_pay_currency)), ''),
        normalized_status
      )
      on conflict (provider, invoice_id, order_id) do update set
        provider_invoice_id = coalesce(excluded.provider_invoice_id, public.crypto_payments.provider_invoice_id),
        provider_payment_id = coalesce(excluded.provider_payment_id, public.crypto_payments.provider_payment_id),
        purchase_id = coalesce(excluded.purchase_id, public.crypto_payments.purchase_id),
        status = excluded.status,
        updated_at = now()
      returning * into payment_row;
    end if;
  end if;

  insert into public.crypto_payment_events (
    crypto_payment_id,
    invoice_id,
    provider,
    provider_invoice_id,
    provider_payment_id,
    status,
    signature,
    payload,
    event_key,
    processed_at
  ) values (
    payment_row.id,
    payment_row.invoice_id,
    'nowpayments',
    nullif(trim(p_provider_invoice_id), ''),
    nullif(trim(p_provider_payment_id), ''),
    normalized_status,
    p_signature,
    p_payload,
    p_event_key,
    now()
  )
  on conflict do nothing;
  get diagnostics event_inserted = row_count;

  if event_inserted = 0 then
    return jsonb_build_object('ok', true, 'duplicate', true);
  end if;

  if payment_row.id is null then
    return jsonb_build_object('ok', true, 'matched', false);
  end if;

  update public.crypto_payments set
    provider_invoice_id = coalesce(nullif(trim(p_provider_invoice_id), ''), provider_invoice_id),
    provider_payment_id = coalesce(nullif(trim(p_provider_payment_id), ''), provider_payment_id),
    purchase_id = coalesce(nullif(trim(p_purchase_id), ''), purchase_id),
    price_amount = coalesce(p_price_amount, price_amount),
    price_currency = upper(coalesce(nullif(trim(p_price_currency), ''), price_currency)),
    pay_amount = coalesce(p_pay_amount, pay_amount),
    actually_paid = coalesce(p_actually_paid, actually_paid),
    pay_currency = coalesce(nullif(lower(trim(p_pay_currency)), ''), pay_currency),
    pay_address = coalesce(nullif(trim(p_pay_address), ''), pay_address),
    outcome_amount = coalesce(p_outcome_amount, outcome_amount),
    outcome_currency = coalesce(nullif(lower(trim(p_outcome_currency)), ''), outcome_currency),
    status = normalized_status,
    raw_ipn_payload = p_payload,
    last_ipn_signature = p_signature,
    last_event_at = now(),
    completed_at = case
      when normalized_status in ('confirmed', 'finished') then coalesce(completed_at, now())
      else completed_at
    end,
    updated_at = now()
  where id = payment_row.id
  returning * into payment_row;

  select i.* into invoice_row
  from public.invoices i
  where i.id = payment_row.invoice_id
  for update;

  if invoice_row.id is null then
    return jsonb_build_object('ok', true, 'matched', true, 'invoice_updated', false);
  end if;

  invoice_was_paid := invoice_row.status = 'paid';

  if normalized_status in ('confirmed', 'finished') then
    insert into public.payments (
      invoice_id,
      amount,
      method,
      provider,
      provider_reference,
      transaction_reference,
      fee_amount,
      net_amount,
      paid_at
    ) values (
      payment_row.invoice_id,
      payment_row.price_amount,
      'crypto_nowpayments',
      'nowpayments',
      coalesce(payment_row.provider_payment_id, payment_row.provider_invoice_id, payment_row.id::text),
      coalesce(payment_row.provider_payment_id, payment_row.provider_invoice_id),
      case
        when payment_row.is_fee_paid_by_user then round(payment_row.price_amount * payment_row.fee_percent / 100, 2)
        else 0
      end,
      payment_row.price_amount,
      now()
    )
    on conflict do nothing;

    update public.invoices set
      status = 'paid',
      payment_method = 'crypto_nowpayments',
      crypto_payment_status = normalized_status,
      nowpayments_invoice_id = coalesce(payment_row.provider_invoice_id, nowpayments_invoice_id),
      nowpayments_payment_id = coalesce(payment_row.provider_payment_id, nowpayments_payment_id),
      nowpayments_purchase_id = coalesce(payment_row.purchase_id, nowpayments_purchase_id),
      nowpayments_pay_currency = coalesce(payment_row.pay_currency, nowpayments_pay_currency),
      nowpayments_pay_amount = coalesce(payment_row.pay_amount, nowpayments_pay_amount),
      nowpayments_pay_address = coalesce(payment_row.pay_address, nowpayments_pay_address),
      updated_at = now()
    where id = payment_row.invoice_id;

    if not invoice_was_paid then
      select c.profile_id into client_profile_id
      from public.clients c
      where c.id = invoice_row.client_id;

      if client_profile_id is not null then
        insert into public.notifications (company_id, recipient_id, type, title, body, route)
        values (
          invoice_row.company_id,
          client_profile_id,
          'payment',
          'Payment confirmed',
          invoice_row.invoice_number || ' has been paid successfully.',
          '/invoices/' || invoice_row.id
        );
      end if;

      insert into public.notifications (company_id, recipient_id, type, title, body, route)
      select
        invoice_row.company_id,
        p.id,
        'payment',
        'Crypto payment received',
        invoice_row.invoice_number || ' was paid through NOWPayments.',
        '/invoices/' || invoice_row.id
      from public.profiles p
      where p.company_id = invoice_row.company_id
        and p.role = 'admin'
        and p.is_active = true
        and p.id is distinct from client_profile_id;
    end if;
  else
    update public.invoices set
      status = case
        when normalized_status = 'refunded' then 'refunded'
        when normalized_status in ('failed', 'expired') then 'payment_failed'
        when status = 'draft' then 'payment_pending'
        else status
      end,
      payment_method = 'crypto_nowpayments',
      crypto_payment_status = normalized_status,
      nowpayments_invoice_id = coalesce(payment_row.provider_invoice_id, nowpayments_invoice_id),
      nowpayments_payment_id = coalesce(payment_row.provider_payment_id, nowpayments_payment_id),
      nowpayments_purchase_id = coalesce(payment_row.purchase_id, nowpayments_purchase_id),
      nowpayments_pay_currency = coalesce(payment_row.pay_currency, nowpayments_pay_currency),
      nowpayments_pay_amount = coalesce(payment_row.pay_amount, nowpayments_pay_amount),
      nowpayments_pay_address = coalesce(payment_row.pay_address, nowpayments_pay_address),
      updated_at = now()
    where id = payment_row.invoice_id
      and status <> 'paid';
  end if;

  return jsonb_build_object(
    'ok', true,
    'matched', true,
    'duplicate', false,
    'invoice_id', payment_row.invoice_id,
    'status', normalized_status
  );
end;
$$;

revoke all on function public.process_nowpayments_ipn(
  text, text, text, text, text, numeric, text, numeric, numeric,
  text, text, numeric, text, text, jsonb, text
) from public;

grant execute on function public.process_nowpayments_ipn(
  text, text, text, text, text, numeric, text, numeric, numeric,
  text, text, numeric, text, text, jsonb, text
) to service_role;

