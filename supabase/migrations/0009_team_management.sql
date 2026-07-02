create table if not exists public.team_invites (
  id uuid primary key default gen_random_uuid(),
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
      'support_agent'
    )
  ),
  permissions jsonb not null default '{}'::jsonb,
  status text not null default 'pending',
  invited_by uuid references public.profiles(id) on delete set null,
  accepted_by uuid references public.profiles(id) on delete set null,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, email)
);

drop trigger if exists touch_team_invites_updated_at on public.team_invites;
create trigger touch_team_invites_updated_at
before update on public.team_invites
for each row execute function public.set_updated_at();

create table if not exists public.role_permissions (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  role text not null,
  feature text not null,
  can_view boolean not null default false,
  can_create boolean not null default false,
  can_edit boolean not null default false,
  can_delete boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (company_id, role, feature)
);

drop trigger if exists touch_role_permissions_updated_at on public.role_permissions;
create trigger touch_role_permissions_updated_at
before update on public.role_permissions
for each row execute function public.set_updated_at();

alter table public.team_invites enable row level security;
alter table public.role_permissions enable row level security;

drop policy if exists "Admins manage team invites" on public.team_invites;
create policy "Admins manage team invites"
on public.team_invites for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

drop policy if exists "Managers read team invites" on public.team_invites;
create policy "Managers read team invites"
on public.team_invites for select
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'project_manager')
);

drop policy if exists "Admins manage role permissions" on public.role_permissions;
create policy "Admins manage role permissions"
on public.role_permissions for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

drop policy if exists "Managers read role permissions" on public.role_permissions;
create policy "Managers read role permissions"
on public.role_permissions for select
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('admin', 'project_manager')
);
