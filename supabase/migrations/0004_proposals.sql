create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create table if not exists public.proposals (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  lead_id uuid references public.leads(id) on delete set null,
  client_id uuid references public.clients(id) on delete set null,
  title text not null,
  service_name text not null,
  package_name text,
  scope text not null,
  timeline text,
  price numeric(12,2) not null default 0,
  currency text not null default 'USD' references public.currencies(code),
  terms text,
  notes text,
  status text not null default 'draft',
  pdf_url text,
  sent_at timestamptz,
  is_ai_generated boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists touch_proposals_updated_at on public.proposals;
create trigger touch_proposals_updated_at
before update on public.proposals
for each row execute function public.set_updated_at();

alter table public.proposals enable row level security;

drop policy if exists "Internal users read proposals" on public.proposals;
create policy "Internal users read proposals"
on public.proposals for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Sales create proposals" on public.proposals;
create policy "Sales create proposals"
on public.proposals for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent')
  and created_by = auth.uid()
);

drop policy if exists "Sales update proposals" on public.proposals;
create policy "Sales update proposals"
on public.proposals for update
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent')
)
with check (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent')
);
