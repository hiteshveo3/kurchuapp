create table if not exists public.ai_usage_events (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete set null,
  action_type text not null,
  provider text,
  model text,
  tokens_used int not null default 0,
  status text not null default 'completed',
  created_at timestamptz not null default now()
);

create table if not exists public.ai_chat_messages (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  profile_id uuid references public.profiles(id) on delete set null,
  role text not null check (role in ('user', 'assistant', 'system')),
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_automation_rules (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  title text not null,
  trigger_text text not null,
  action_text text not null,
  is_enabled boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists touch_ai_automation_rules_updated_at on public.ai_automation_rules;
create trigger touch_ai_automation_rules_updated_at
before update on public.ai_automation_rules
for each row execute function public.set_updated_at();

create table if not exists public.ai_automation_logs (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  rule_id uuid references public.ai_automation_rules(id) on delete set null,
  type text not null,
  trigger_text text not null,
  status text not null default 'completed',
  details text,
  created_at timestamptz not null default now()
);

create table if not exists public.ai_pending_drafts (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  type text not null,
  title text not null,
  source_table text,
  source_id uuid,
  route text,
  status text not null default 'pending_review',
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists touch_ai_pending_drafts_updated_at on public.ai_pending_drafts;
create trigger touch_ai_pending_drafts_updated_at
before update on public.ai_pending_drafts
for each row execute function public.set_updated_at();

create index if not exists idx_ai_usage_company_created
on public.ai_usage_events(company_id, created_at desc);

create index if not exists idx_ai_chat_company_created
on public.ai_chat_messages(company_id, created_at desc);

create index if not exists idx_ai_rules_company_enabled
on public.ai_automation_rules(company_id, is_enabled);

create index if not exists idx_ai_logs_company_created
on public.ai_automation_logs(company_id, created_at desc);

alter table public.ai_usage_events enable row level security;
alter table public.ai_chat_messages enable row level security;
alter table public.ai_automation_rules enable row level security;
alter table public.ai_automation_logs enable row level security;
alter table public.ai_pending_drafts enable row level security;

drop policy if exists "Internal users read ai usage" on public.ai_usage_events;
create policy "Internal users read ai usage"
on public.ai_usage_events for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users create ai usage" on public.ai_usage_events;
create policy "Internal users create ai usage"
on public.ai_usage_events for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users read ai chat" on public.ai_chat_messages;
create policy "Internal users read ai chat"
on public.ai_chat_messages for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users create ai chat" on public.ai_chat_messages;
create policy "Internal users create ai chat"
on public.ai_chat_messages for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users manage ai rules" on public.ai_automation_rules;
create policy "Internal users manage ai rules"
on public.ai_automation_rules for all
to authenticated
using (company_id = public.current_company_id() and public.is_internal())
with check (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users read ai logs" on public.ai_automation_logs;
create policy "Internal users read ai logs"
on public.ai_automation_logs for select
to authenticated
using (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users create ai logs" on public.ai_automation_logs;
create policy "Internal users create ai logs"
on public.ai_automation_logs for insert
to authenticated
with check (company_id = public.current_company_id() and public.is_internal());

drop policy if exists "Internal users manage ai pending drafts" on public.ai_pending_drafts;
create policy "Internal users manage ai pending drafts"
on public.ai_pending_drafts for all
to authenticated
using (company_id = public.current_company_id() and public.is_internal())
with check (company_id = public.current_company_id() and public.is_internal());
