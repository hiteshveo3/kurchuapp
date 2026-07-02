-- Create conversations atomically and ensure customer chats include Kurchu
-- staff instead of becoming self-only conversations.

create or replace function public.kurchu_start_conversation(
  requested_type text,
  requested_title text,
  requested_project_id uuid default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  caller_id uuid := auth.uid();
  caller_company_id uuid := public.current_company_id();
  caller_role text := public.current_role();
  conversation_id uuid;
  safe_type text;
  safe_title text;
begin
  if caller_id is null or caller_company_id is null then
    raise exception 'An authenticated company profile is required';
  end if;

  safe_type := case
    when caller_role = 'client' then 'client'
    when requested_type in ('client', 'project', 'team', 'internal') then requested_type
    else 'client'
  end;
  safe_title := nullif(trim(coalesce(requested_title, '')), '');
  if safe_title is null then
    raise exception 'Conversation title is required';
  end if;

  if requested_project_id is not null and not exists (
    select 1
    from public.projects p
    left join public.clients c on c.id = p.client_id
    where p.id = requested_project_id
      and p.company_id = caller_company_id
      and (
        public.is_internal()
        or c.profile_id = caller_id
      )
  ) then
    raise exception 'Project is not available for this conversation';
  end if;

  insert into public.conversations (
    company_id,
    type,
    title,
    project_id,
    created_by,
    is_archived,
    member_count
  ) values (
    caller_company_id,
    safe_type,
    safe_title,
    requested_project_id,
    caller_id,
    false,
    1
  )
  returning id into conversation_id;

  insert into public.conversation_participants (conversation_id, profile_id)
  values (conversation_id, caller_id)
  on conflict do nothing;

  if caller_role = 'client' then
    insert into public.conversation_participants (conversation_id, profile_id)
    select conversation_id, p.id
    from public.profiles p
    where p.company_id = caller_company_id
      and p.is_active = true
      and p.role in ('admin', 'support_agent')
      and p.id <> caller_id
    on conflict do nothing;
  end if;

  update public.conversations c
  set member_count = (
    select count(*)
    from public.conversation_participants cp
    where cp.conversation_id = c.id
  )
  where c.id = conversation_id;

  return conversation_id;
end;
$$;

revoke all on function public.kurchu_start_conversation(text, text, uuid) from public;
grant execute on function public.kurchu_start_conversation(text, text, uuid) to authenticated;

