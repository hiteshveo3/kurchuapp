create table if not exists public.contracts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  client_id uuid references public.clients(id) on delete set null,
  project_id uuid references public.projects(id) on delete set null,
  title text not null,
  content text not null,
  status text not null default 'draft',
  sent_at timestamptz,
  expires_at date,
  signed_at timestamptz,
  signed_document_url text,
  signed_document_bucket text,
  signed_document_path text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists touch_contracts_updated_at on public.contracts;
create trigger touch_contracts_updated_at
before update on public.contracts
for each row execute function public.set_updated_at();

create index if not exists idx_contracts_company_status
on public.contracts(company_id, status);

create index if not exists idx_contracts_client
on public.contracts(client_id);

alter table public.contracts enable row level security;

drop policy if exists "Internal users read contracts" on public.contracts;
create policy "Internal users read contracts"
on public.contracts for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Clients read own contracts" on public.contracts;
create policy "Clients read own contracts"
on public.contracts for select
to authenticated
using (
  company_id = public.current_company_id()
  and client_id in (
    select id from public.clients where profile_id = auth.uid()
  )
);

drop policy if exists "Admins create contracts" on public.contracts;
create policy "Admins create contracts"
on public.contracts for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent', 'project_manager')
  and created_by = auth.uid()
);

drop policy if exists "Admins update contracts" on public.contracts;
create policy "Admins update contracts"
on public.contracts for update
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent', 'project_manager')
)
with check (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'sales_agent', 'project_manager')
);

drop policy if exists "Clients upload signed contracts" on public.contracts;
create policy "Clients upload signed contracts"
on public.contracts for update
to authenticated
using (
  company_id = public.current_company_id()
  and client_id in (
    select id from public.clients where profile_id = auth.uid()
  )
)
with check (
  company_id = public.current_company_id()
  and client_id in (
    select id from public.clients where profile_id = auth.uid()
  )
);
