-- Phase 34: real in-app notification helpers and route/access hardening.

create or replace function public.kurchu_create_notification(
  target_profile_id uuid,
  notification_type text,
  notification_title text,
  notification_body text,
  notification_route text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  company uuid;
  notification_id uuid;
begin
  company := public.current_company_id();
  if company is null then
    raise exception 'No active company for notification';
  end if;

  if not exists (
    select 1
    from public.profiles p
    where p.id = target_profile_id
      and p.company_id = company
      and p.is_active = true
  ) then
    raise exception 'Notification recipient is not in this company';
  end if;

  insert into public.notifications (
    company_id,
    recipient_id,
    type,
    title,
    body,
    route
  )
  values (
    company,
    target_profile_id,
    coalesce(nullif(trim(notification_type), ''), 'general'),
    coalesce(nullif(trim(notification_title), ''), 'Kurchu update'),
    coalesce(nullif(trim(notification_body), ''), ''),
    nullif(trim(coalesce(notification_route, '')), '')
  )
  returning id into notification_id;

  return notification_id;
end;
$$;

create or replace function public.kurchu_notify_roles(
  notification_type text,
  notification_title text,
  notification_body text,
  notification_route text default null,
  target_roles text[] default array['admin']
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  company uuid;
  inserted_count integer;
begin
  company := public.current_company_id();
  if company is null then
    raise exception 'No active company for notification';
  end if;

  with inserted as (
    insert into public.notifications (
      company_id,
      recipient_id,
      type,
      title,
      body,
      route
    )
    select
      company,
      p.id,
      coalesce(nullif(trim(notification_type), ''), 'general'),
      coalesce(nullif(trim(notification_title), ''), 'Kurchu update'),
      coalesce(nullif(trim(notification_body), ''), ''),
      nullif(trim(coalesce(notification_route, '')), '')
    from public.profiles p
    where p.company_id = company
      and p.is_active = true
      and p.role = any(target_roles)
      and p.id <> auth.uid()
    returning 1
  )
  select count(*) into inserted_count from inserted;

  return inserted_count;
end;
$$;

grant execute on function public.kurchu_create_notification(
  uuid,
  text,
  text,
  text,
  text
) to authenticated;

grant execute on function public.kurchu_notify_roles(
  text,
  text,
  text,
  text,
  text[]
) to authenticated;

drop policy if exists "Support agents read company projects" on public.projects;
create policy "Support agents read company projects"
on public.projects for select
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('support_agent', 'project_manager', 'team_member')
);

drop policy if exists "Support agents read company tasks" on public.tasks;
create policy "Support agents read company tasks"
on public.tasks for select
to authenticated
using (
  company_id = public.current_company_id()
  and public.current_role() in ('support_agent', 'project_manager')
);
