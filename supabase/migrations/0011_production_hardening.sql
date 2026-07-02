-- Kurchu production hardening foundations.
-- Run after 0010_services_bookings.sql.

create table if not exists public.notification_devices (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null default 'android',
  fcm_token text not null,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (profile_id, fcm_token)
);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  company_id uuid references public.companies(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  entity_table text,
  entity_id text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.login_events (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references public.profiles(id) on delete set null,
  company_id uuid references public.companies(id) on delete cascade,
  device text,
  location text,
  ip_address inet,
  status text not null default 'success',
  created_at timestamptz not null default now()
);

create index if not exists idx_notification_devices_profile
on public.notification_devices(profile_id, last_seen_at desc);

create index if not exists idx_audit_logs_company_created
on public.audit_logs(company_id, created_at desc);

create index if not exists idx_login_events_profile_created
on public.login_events(profile_id, created_at desc);

drop trigger if exists touch_notification_devices_updated_at on public.notification_devices;
create trigger touch_notification_devices_updated_at
before update on public.notification_devices
for each row execute function public.set_updated_at();

alter table public.notification_devices enable row level security;
alter table public.audit_logs enable row level security;
alter table public.login_events enable row level security;

drop policy if exists "Users manage own notification devices" on public.notification_devices;
create policy "Users manage own notification devices"
on public.notification_devices for all
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());

drop policy if exists "Admins read notification devices" on public.notification_devices;
create policy "Admins read notification devices"
on public.notification_devices for select
to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = notification_devices.profile_id
      and p.company_id = public.current_company_id()
      and public.is_admin()
  )
);

drop policy if exists "Internal users create audit logs" on public.audit_logs;
create policy "Internal users create audit logs"
on public.audit_logs for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and (actor_id = auth.uid() or actor_id is null)
  and public.is_internal()
);

drop policy if exists "Admins read audit logs" on public.audit_logs;
create policy "Admins read audit logs"
on public.audit_logs for select
to authenticated
using (company_id = public.current_company_id() and public.is_admin());

drop policy if exists "Users create own login events" on public.login_events;
create policy "Users create own login events"
on public.login_events for insert
to authenticated
with check (
  profile_id = auth.uid()
  and company_id = public.current_company_id()
);

drop policy if exists "Users read own login events" on public.login_events;
create policy "Users read own login events"
on public.login_events for select
to authenticated
using (
  profile_id = auth.uid()
  or (company_id = public.current_company_id() and public.is_admin())
);

create or replace function public.record_audit_log(
  action text,
  entity_table text default null,
  entity_id text default null,
  metadata jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_id uuid;
begin
  insert into public.audit_logs (
    company_id,
    actor_id,
    action,
    entity_table,
    entity_id,
    metadata
  )
  values (
    public.current_company_id(),
    auth.uid(),
    action,
    entity_table,
    entity_id,
    coalesce(metadata, '{}'::jsonb)
  )
  returning id into new_id;

  return new_id;
end;
$$;

do $$
declare
  realtime_table text;
begin
  foreach realtime_table in array array[
    'notifications',
    'messages',
    'conversation_participants',
    'support_tickets',
    'ticket_messages',
    'projects',
    'milestones',
    'tasks',
    'leads',
    'clients',
    'invoices',
    'payments',
    'crypto_payments',
    'files',
    'referrals',
    'commissions',
    'withdrawal_requests',
    'services',
    'service_packages',
    'bookings',
    'team_invites',
    'role_permissions',
    'ai_chat_messages',
    'ai_pending_drafts',
    'ai_automation_logs'
  ]
  loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', realtime_table);
    exception
      when duplicate_object then null;
      when undefined_table then null;
      when undefined_object then null;
    end;
  end loop;
end $$;

select 'Kurchu production hardening foundations ready' as status;
