-- Invoice reliability: real line items, PDF metadata, send/view lifecycle,
-- and audit-friendly timestamps.

alter table public.invoices
  add column if not exists items jsonb not null default '[]'::jsonb,
  add column if not exists subtotal numeric(12,2) not null default 0,
  add column if not exists discount numeric(12,2) not null default 0,
  add column if not exists tax numeric(12,2) not null default 0,
  add column if not exists tax_rate numeric(8,4) not null default 0,
  add column if not exists notes text,
  add column if not exists pdf_storage_path text,
  add column if not exists sent_at timestamptz,
  add column if not exists viewed_at timestamptz,
  add column if not exists last_sent_to text,
  add column if not exists last_send_error text,
  add column if not exists email_sent_at timestamptz;

update public.invoices
set
  subtotal = case when subtotal = 0 then amount else subtotal end,
  items = case
    when jsonb_array_length(items) = 0 then jsonb_build_array(
      jsonb_build_object(
        'name',
        'Professional services',
        'quantity',
        1,
        'unit_price',
        amount
      )
    )
    else items
  end
where amount > 0;

create index if not exists idx_invoices_company_sent
on public.invoices(company_id, sent_at desc);

create index if not exists idx_invoices_client_due
on public.invoices(client_id, due_date desc);

create or replace function public.mark_invoice_viewed(p_invoice_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.invoices i
  set viewed_at = coalesce(i.viewed_at, now())
  where i.id = p_invoice_id
    and (
      i.company_id = public.current_company_id()
      or exists (
        select 1
        from public.clients c
        where c.id = i.client_id
          and c.profile_id = auth.uid()
      )
    );
end;
$$;

grant execute on function public.mark_invoice_viewed(uuid) to authenticated;

select 'Invoice PDF/send hardening ready' as status;
