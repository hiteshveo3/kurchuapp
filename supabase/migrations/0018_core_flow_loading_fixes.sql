-- Fix recursive messaging RLS and allow customers to create their own
-- planning-stage projects without access to another customer's records.

create or replace function public.is_conversation_participant(
  target_conversation_id uuid,
  target_profile_id uuid default auth.uid()
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.conversation_participants cp
    where cp.conversation_id = target_conversation_id
      and cp.profile_id = target_profile_id
  )
$$;

create or replace function public.can_join_conversation(
  target_conversation_id uuid,
  target_profile_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.conversations c
    join public.profiles p on p.id = target_profile_id
    where c.id = target_conversation_id
      and c.company_id = public.current_company_id()
      and p.company_id = c.company_id
      and (
        (target_profile_id = auth.uid() and c.created_by = auth.uid())
        or public.is_internal()
      )
  )
$$;

revoke all on function public.is_conversation_participant(uuid, uuid) from public;
revoke all on function public.can_join_conversation(uuid, uuid) from public;
grant execute on function public.is_conversation_participant(uuid, uuid) to authenticated;
grant execute on function public.can_join_conversation(uuid, uuid) to authenticated;

drop policy if exists "Conversation participants read conversations" on public.conversations;
create policy "Conversation participants read conversations"
on public.conversations for select
to authenticated
using (
  public.is_conversation_participant(id)
  or (company_id = public.current_company_id() and public.is_admin())
);

drop policy if exists "Participants visible to participants" on public.conversation_participants;
create policy "Participants visible to participants"
on public.conversation_participants for select
to authenticated
using (
  profile_id = auth.uid()
  or public.is_conversation_participant(conversation_id)
);

drop policy if exists "Users add own conversation participation" on public.conversation_participants;
create policy "Users add permitted conversation participation"
on public.conversation_participants for insert
to authenticated
with check (
  public.can_join_conversation(conversation_id, profile_id)
);

drop policy if exists "Participants read messages" on public.messages;
create policy "Participants read messages"
on public.messages for select
to authenticated
using (public.is_conversation_participant(conversation_id));

drop policy if exists "Participants send messages" on public.messages;
create policy "Participants send messages"
on public.messages for insert
to authenticated
with check (
  sender_id = auth.uid()
  and public.is_conversation_participant(conversation_id)
);

drop policy if exists "Participants update conversations" on public.conversations;
create policy "Participants update conversations"
on public.conversations for update
to authenticated
using (public.is_conversation_participant(id))
with check (
  company_id = public.current_company_id()
  and public.is_conversation_participant(id)
);

drop policy if exists "Clients create own planning projects" on public.projects;
create policy "Clients create own planning projects"
on public.projects for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and public.current_role() = 'client'
  and manager_id is null
  and status = 'planning'
  and progress = 0
  and exists (
    select 1
    from public.clients c
    where c.id = projects.client_id
      and c.profile_id = auth.uid()
      and c.company_id = projects.company_id
  )
);

