-- Kurchu V1 initial Supabase schema
-- Run this in Supabase SQL Editor for project qbgsrhurzxuzliuskxqk.
-- It creates the company, admin profile, core CRM/delivery tables, and RLS foundations.

create extension if not exists pgcrypto;

do $$
begin
  if not exists (select 1 from auth.users where lower(email) = 'thekurchu@gmail.com') then
    raise exception 'Admin auth user thekurchu@gmail.com was not found. Create it in Supabase Auth first, then rerun this SQL.';
  end if;
end $$;

create table if not exists public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  email text,
  phone text,
  address text,
  default_currency text not null default 'USD',
  timezone text not null default 'Asia/Karachi',
  invoice_prefix text not null default 'INV-',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.currencies (
  code text primary key,
  name text not null,
  symbol text not null,
  is_enabled boolean not null default true
);

insert into public.currencies (code, name, symbol, is_enabled)
values
  ('USD', 'US Dollar', '$', true),
  ('AED', 'UAE Dirham', 'AED', true),
  ('GBP', 'British Pound', '£', true),
  ('EUR', 'Euro', '€', true),
  ('PKR', 'Pakistani Rupee', 'Rs', true),
  ('CAD', 'Canadian Dollar', 'C$', true),
  ('AUD', 'Australian Dollar', 'A$', true)
on conflict (code) do update
set name = excluded.name,
    symbol = excluded.symbol,
    is_enabled = excluded.is_enabled;

insert into public.companies (name, slug, email, default_currency, timezone, invoice_prefix)
values ('Kurchu', 'kurchu', 'thekurchu@gmail.com', 'USD', 'Asia/Karachi', 'INV-')
on conflict (slug) do update
set name = excluded.name,
    email = excluded.email,
    default_currency = excluded.default_currency,
    timezone = excluded.timezone,
    invoice_prefix = excluded.invoice_prefix,
    updated_at = now();

create table if not exists public.company_currencies (
  company_id uuid not null references public.companies(id) on delete cascade,
  currency_code text not null references public.currencies(code),
  is_default boolean not null default false,
  primary key (company_id, currency_code)
);

insert into public.company_currencies (company_id, currency_code, is_default)
select c.id, v.code, v.is_default
from public.companies c
cross join (
  values
    ('USD', true),
    ('AED', false),
    ('GBP', false),
    ('EUR', false),
    ('PKR', false)
) as v(code, is_default)
where c.slug = 'kurchu'
on conflict (company_id, currency_code) do update
set is_default = excluded.is_default;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  company_id uuid not null references public.companies(id) on delete cascade,
  full_name text not null,
  email text not null,
  phone text,
  role text not null check (
    role in (
      'admin',
      'sales_agent',
      'project_manager',
      'team_member',
      'support_agent',
      'client',
      'referral_partner'
    )
  ),
  avatar_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into public.profiles (id, company_id, full_name, email, role, is_active)
select u.id, c.id, 'Sameer Ahmad', lower(u.email), 'admin', true
from auth.users u
cross join public.companies c
where lower(u.email) = 'thekurchu@gmail.com'
  and c.slug = 'kurchu'
on conflict (id) do update
set company_id = excluded.company_id,
    full_name = excluded.full_name,
    email = excluded.email,
    role = excluded.role,
    is_active = true,
    updated_at = now();

update auth.users
set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
  || jsonb_build_object('name', 'Sameer Ahmad', 'role', 'admin')
where lower(email) = 'thekurchu@gmail.com';

create or replace function public.current_profile()
returns public.profiles
language sql
stable
security definer
set search_path = public
as $$
  select *
  from public.profiles
  where id = auth.uid()
  limit 1
$$;

create or replace function public.current_company_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select company_id
  from public.profiles
  where id = auth.uid()
  limit 1
$$;

create or replace function public.current_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select role
  from public.profiles
  where id = auth.uid()
  limit 1
$$;

create or replace function public.is_internal()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_role() in ('admin', 'sales_agent', 'project_manager', 'team_member', 'support_agent'), false)
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.current_role() = 'admin', false)
$$;

create table if not exists public.clients (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete set null,
  name text not null,
  company_name text,
  email text,
  phone text,
  country text,
  status text not null default 'active',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  assigned_to uuid references public.profiles(id) on delete set null,
  client_id uuid references public.clients(id) on delete set null,
  name text not null,
  company_name text,
  email text,
  phone text,
  country text,
  source text not null default 'manual',
  service_type text,
  budget numeric(12,2),
  currency text not null default 'USD' references public.currencies(code),
  status text not null default 'new',
  lead_score int check (lead_score between 0 and 100),
  ai_summary text,
  next_follow_up_at timestamptz,
  internal_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  client_id uuid not null references public.clients(id) on delete cascade,
  manager_id uuid references public.profiles(id) on delete set null,
  name text not null,
  description text,
  status text not null default 'active',
  progress int not null default 0 check (progress between 0 and 100),
  start_date date,
  due_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.project_members (
  project_id uuid not null references public.projects(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member',
  primary key (project_id, profile_id)
);

create table if not exists public.milestones (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  title text not null,
  description text,
  status text not null default 'pending',
  due_date date,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  project_id uuid references public.projects(id) on delete cascade,
  milestone_id uuid references public.milestones(id) on delete set null,
  assigned_to uuid references public.profiles(id) on delete set null,
  created_by uuid references public.profiles(id) on delete set null,
  title text not null,
  description text,
  status text not null default 'todo',
  priority text not null default 'normal',
  due_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  type text not null default 'client',
  title text,
  project_id uuid references public.projects(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.conversation_participants (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  last_read_at timestamptz,
  primary key (conversation_id, profile_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text,
  message_type text not null default 'text',
  attachment_url text,
  created_at timestamptz not null default now()
);

create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  client_id uuid references public.clients(id) on delete set null,
  created_by uuid references public.profiles(id) on delete set null,
  assigned_to uuid references public.profiles(id) on delete set null,
  subject text not null,
  description text,
  status text not null default 'open',
  priority text not null default 'normal',
  ai_suggested_reply text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  client_id uuid not null references public.clients(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null,
  invoice_number text not null,
  currency text not null default 'USD' references public.currencies(code),
  amount numeric(12,2) not null,
  status text not null default 'draft',
  due_date date,
  pdf_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, invoice_number)
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  amount numeric(12,2) not null,
  method text,
  paid_at timestamptz not null default now(),
  recorded_by uuid references public.profiles(id) on delete set null
);

create table if not exists public.referral_partners (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete cascade,
  referral_code text not null unique,
  status text not null default 'active',
  created_at timestamptz not null default now()
);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  partner_id uuid not null references public.referral_partners(id) on delete cascade,
  lead_id uuid references public.leads(id) on delete set null,
  business_name text not null,
  service_interest text,
  status text not null default 'pending',
  commission_amount numeric(12,2) not null default 0,
  commission_status text not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.files (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  project_id uuid references public.projects(id) on delete cascade,
  client_id uuid references public.clients(id) on delete set null,
  uploaded_by uuid references public.profiles(id) on delete set null,
  name text not null,
  bucket text not null,
  path text not null,
  mime_type text,
  size_bytes bigint,
  visibility text not null default 'internal',
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  route text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_logs (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  requested_by uuid references public.profiles(id) on delete set null,
  feature text not null,
  model text,
  input_summary text,
  output_summary text,
  human_approval_required boolean not null default true,
  approved_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_profiles_company_role on public.profiles(company_id, role);
create index if not exists idx_leads_company_status on public.leads(company_id, status);
create index if not exists idx_projects_company_status on public.projects(company_id, status);
create index if not exists idx_tasks_assigned_status on public.tasks(assigned_to, status);
create index if not exists idx_invoices_company_status on public.invoices(company_id, status);
create index if not exists idx_messages_conversation_created on public.messages(conversation_id, created_at desc);
create index if not exists idx_notifications_recipient_created on public.notifications(recipient_id, created_at desc);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists touch_companies_updated_at on public.companies;
create trigger touch_companies_updated_at
before update on public.companies
for each row execute function public.touch_updated_at();

drop trigger if exists touch_profiles_updated_at on public.profiles;
create trigger touch_profiles_updated_at
before update on public.profiles
for each row execute function public.touch_updated_at();

drop trigger if exists touch_clients_updated_at on public.clients;
create trigger touch_clients_updated_at
before update on public.clients
for each row execute function public.touch_updated_at();

drop trigger if exists touch_leads_updated_at on public.leads;
create trigger touch_leads_updated_at
before update on public.leads
for each row execute function public.touch_updated_at();

drop trigger if exists touch_projects_updated_at on public.projects;
create trigger touch_projects_updated_at
before update on public.projects
for each row execute function public.touch_updated_at();

drop trigger if exists touch_tasks_updated_at on public.tasks;
create trigger touch_tasks_updated_at
before update on public.tasks
for each row execute function public.touch_updated_at();

drop trigger if exists touch_invoices_updated_at on public.invoices;
create trigger touch_invoices_updated_at
before update on public.invoices
for each row execute function public.touch_updated_at();

drop trigger if exists touch_referrals_updated_at on public.referrals;
create trigger touch_referrals_updated_at
before update on public.referrals
for each row execute function public.touch_updated_at();

alter table public.companies enable row level security;
alter table public.company_currencies enable row level security;
alter table public.currencies enable row level security;
alter table public.profiles enable row level security;
alter table public.clients enable row level security;
alter table public.leads enable row level security;
alter table public.projects enable row level security;
alter table public.project_members enable row level security;
alter table public.milestones enable row level security;
alter table public.tasks enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_participants enable row level security;
alter table public.messages enable row level security;
alter table public.support_tickets enable row level security;
alter table public.invoices enable row level security;
alter table public.payments enable row level security;
alter table public.referral_partners enable row level security;
alter table public.referrals enable row level security;
alter table public.files enable row level security;
alter table public.notifications enable row level security;
alter table public.ai_logs enable row level security;

do $$
declare
  policy_record record;
begin
  for policy_record in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'companies',
        'company_currencies',
        'currencies',
        'profiles',
        'clients',
        'leads',
        'projects',
        'project_members',
        'milestones',
        'tasks',
        'conversations',
        'conversation_participants',
        'messages',
        'support_tickets',
        'invoices',
        'payments',
        'referral_partners',
        'referrals',
        'files',
        'notifications',
        'ai_logs'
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

create policy "Currencies are readable by authenticated users"
on public.currencies for select
to authenticated
using (true);

create policy "Users can read their company"
on public.companies for select
to authenticated
using (id = public.current_company_id());

create policy "Admins can update their company"
on public.companies for update
to authenticated
using (id = public.current_company_id() and public.is_admin())
with check (id = public.current_company_id() and public.is_admin());

create policy "Company currencies readable"
on public.company_currencies for select
to authenticated
using (company_id = public.current_company_id());

create policy "Profiles visible in same company"
on public.profiles for select
to authenticated
using (company_id = public.current_company_id());

create policy "Users can update own profile"
on public.profiles for update
to authenticated
using (id = auth.uid())
with check (id = auth.uid());

create policy "Admins can manage profiles"
on public.profiles for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Internal users manage clients"
on public.clients for all
to authenticated
using (company_id = public.current_company_id() and public.is_internal())
with check (company_id = public.current_company_id() and public.is_internal());

create policy "Clients can read own client profile"
on public.clients for select
to authenticated
using (profile_id = auth.uid());

create policy "Admins and sales manage leads"
on public.leads for all
to authenticated
using (company_id = public.current_company_id() and public.current_role() in ('admin', 'sales_agent'))
with check (company_id = public.current_company_id() and public.current_role() in ('admin', 'sales_agent'));

create policy "Internal users read company projects"
on public.projects for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

create policy "Project managers manage projects"
on public.projects for all
to authenticated
using (company_id = public.current_company_id() and public.current_role() in ('admin', 'project_manager'))
with check (company_id = public.current_company_id() and public.current_role() in ('admin', 'project_manager'));

create policy "Clients read own projects"
on public.projects for select
to authenticated
using (
  exists (
    select 1 from public.clients c
    where c.id = projects.client_id
      and c.profile_id = auth.uid()
  )
);

create policy "Project members readable"
on public.project_members for select
to authenticated
using (
  exists (
    select 1 from public.projects p
    where p.id = project_members.project_id
      and p.company_id = public.current_company_id()
  )
);

create policy "Project managers manage members"
on public.project_members for all
to authenticated
using (public.current_role() in ('admin', 'project_manager'))
with check (public.current_role() in ('admin', 'project_manager'));

create policy "Milestones visible through projects"
on public.milestones for select
to authenticated
using (
  exists (
    select 1 from public.projects p
    left join public.clients c on c.id = p.client_id
    where p.id = milestones.project_id
      and (
        (p.company_id = public.current_company_id() and public.is_internal())
        or c.profile_id = auth.uid()
      )
  )
);

create policy "Project managers manage milestones"
on public.milestones for all
to authenticated
using (public.current_role() in ('admin', 'project_manager'))
with check (public.current_role() in ('admin', 'project_manager'));

create policy "Tasks visible to assignee and internal managers"
on public.tasks for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    assigned_to = auth.uid()
    or public.current_role() in ('admin', 'project_manager', 'support_agent')
  )
);

create policy "Internal users manage tasks"
on public.tasks for all
to authenticated
using (company_id = public.current_company_id() and public.is_internal())
with check (company_id = public.current_company_id() and public.is_internal());

create policy "Conversation participants read conversations"
on public.conversations for select
to authenticated
using (
  exists (
    select 1 from public.conversation_participants cp
    where cp.conversation_id = conversations.id
      and cp.profile_id = auth.uid()
  )
  or (company_id = public.current_company_id() and public.is_admin())
);

create policy "Internal users create conversations"
on public.conversations for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

create policy "Participants visible to participants"
on public.conversation_participants for select
to authenticated
using (
  profile_id = auth.uid()
  or exists (
    select 1 from public.conversation_participants cp
    where cp.conversation_id = conversation_participants.conversation_id
      and cp.profile_id = auth.uid()
  )
);

create policy "Participants read messages"
on public.messages for select
to authenticated
using (
  exists (
    select 1 from public.conversation_participants cp
    where cp.conversation_id = messages.conversation_id
      and cp.profile_id = auth.uid()
  )
);

create policy "Participants send messages"
on public.messages for insert
to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversation_participants cp
    where cp.conversation_id = messages.conversation_id
      and cp.profile_id = auth.uid()
  )
);

create policy "Support visibility"
on public.support_tickets for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    public.current_role() in ('admin', 'support_agent')
    or created_by = auth.uid()
  )
);

create policy "Support manage tickets"
on public.support_tickets for all
to authenticated
using (company_id = public.current_company_id() and public.current_role() in ('admin', 'support_agent'))
with check (company_id = public.current_company_id() and public.current_role() in ('admin', 'support_agent'));

create policy "Clients create tickets"
on public.support_tickets for insert
to authenticated
with check (company_id = public.current_company_id() and created_by = auth.uid());

create policy "Invoice visibility"
on public.invoices for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    public.current_role() = 'admin'
    or exists (
      select 1 from public.clients c
      where c.id = invoices.client_id
        and c.profile_id = auth.uid()
    )
  )
);

create policy "Admins manage invoices"
on public.invoices for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Payment visibility through invoices"
on public.payments for select
to authenticated
using (
  exists (
    select 1 from public.invoices i
    left join public.clients c on c.id = i.client_id
    where i.id = payments.invoice_id
      and (
        (i.company_id = public.current_company_id() and public.is_admin())
        or c.profile_id = auth.uid()
      )
  )
);

create policy "Admins manage payments"
on public.payments for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

create policy "Partners read own partner row"
on public.referral_partners for select
to authenticated
using (profile_id = auth.uid() or (company_id = public.current_company_id() and public.is_admin()));

create policy "Admins manage partners"
on public.referral_partners for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Partners read own referrals"
on public.referrals for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    public.is_admin()
    or exists (
      select 1 from public.referral_partners rp
      where rp.id = referrals.partner_id
        and rp.profile_id = auth.uid()
    )
  )
);

create policy "Admins manage referrals"
on public.referrals for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "File visibility"
on public.files for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    visibility = 'client'
    or public.is_internal()
    or uploaded_by = auth.uid()
  )
);

create policy "Authenticated upload file records"
on public.files for insert
to authenticated
with check (company_id = public.current_company_id() and uploaded_by = auth.uid());

create policy "Users read own notifications"
on public.notifications for select
to authenticated
using (recipient_id = auth.uid());

create policy "Users update own notifications"
on public.notifications for update
to authenticated
using (recipient_id = auth.uid())
with check (recipient_id = auth.uid());

create policy "Internal users insert notifications"
on public.notifications for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

create policy "Admins read AI logs"
on public.ai_logs for select
to authenticated
using (company_id = public.current_company_id() and public.is_admin());

create policy "Internal users insert AI logs"
on public.ai_logs for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

insert into storage.buckets (id, name, public, file_size_limit)
values
  ('avatars', 'avatars', true, 5242880),
  ('documents', 'documents', false, 52428800),
  ('project-files', 'project-files', false, 52428800),
  ('chat-attachments', 'chat-attachments', false, 52428800),
  ('voice-notes', 'voice-notes', false, 10485760)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

select
  'Kurchu schema ready' as status,
  (select id from public.companies where slug = 'kurchu') as company_id,
  (select id from public.profiles where email = 'thekurchu@gmail.com') as admin_profile_id;
