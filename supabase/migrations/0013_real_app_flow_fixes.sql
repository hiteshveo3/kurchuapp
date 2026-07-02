-- Kurchu real app flow fixes.
-- Aligns messaging columns/policies with the Flutter app and removes a few
-- blockers that made real chat/project flows fall back to preview behavior.

alter table public.conversations
  add column if not exists created_by uuid references public.profiles(id) on delete set null,
  add column if not exists is_archived boolean not null default false,
  add column if not exists last_message text,
  add column if not exists last_message_type text not null default 'text',
  add column if not exists last_message_at timestamptz,
  add column if not exists unread_count integer not null default 0,
  add column if not exists member_count integer not null default 1,
  add column if not exists avatar_url text;

alter table public.messages
  add column if not exists file_name text,
  add column if not exists file_size integer,
  add column if not exists duration_seconds integer,
  add column if not exists is_read boolean not null default true,
  add column if not exists deleted_at timestamptz;

create index if not exists idx_conversations_company_updated
on public.conversations(company_id, updated_at desc);

drop policy if exists "Company users create conversations" on public.conversations;
create policy "Company users create conversations"
on public.conversations for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and created_by = auth.uid()
);

drop policy if exists "Conversation creators read conversations" on public.conversations;
create policy "Conversation creators read conversations"
on public.conversations for select
to authenticated
using (
  company_id = public.current_company_id()
  and created_by = auth.uid()
);

drop policy if exists "Users add own conversation participation" on public.conversation_participants;
create policy "Users add own conversation participation"
on public.conversation_participants for insert
to authenticated
with check (
  profile_id = auth.uid()
  and exists (
    select 1 from public.conversations c
    where c.id = conversation_participants.conversation_id
      and c.company_id = public.current_company_id()
      and (c.created_by = auth.uid() or public.is_internal())
  )
);

drop policy if exists "Users update own conversation participation" on public.conversation_participants;
create policy "Users update own conversation participation"
on public.conversation_participants for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());

alter table public.support_tickets
  add column if not exists project_id uuid references public.projects(id) on delete set null,
  add column if not exists category text not null default 'general',
  add column if not exists sla_deadline timestamptz,
  add column if not exists resolved_at timestamptz,
  add column if not exists client_rating integer,
  add column if not exists ai_summary text,
  add column if not exists attachment_name text;

create table if not exists public.ticket_messages (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.support_tickets(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete set null,
  content text not null,
  is_internal boolean not null default false,
  is_ai_generated boolean not null default false,
  approved_by uuid references public.profiles(id) on delete set null,
  attachment_name text,
  created_at timestamptz not null default now()
);

create index if not exists idx_ticket_messages_ticket_created
on public.ticket_messages(ticket_id, created_at);

create table if not exists public.knowledge_articles (
  id uuid primary key default gen_random_uuid(),
  company_id uuid references public.companies(id) on delete cascade,
  title text not null,
  content text not null,
  category text not null default 'general',
  tags text[] not null default '{}',
  is_published boolean not null default true,
  view_count integer not null default 0,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.ticket_messages enable row level security;
alter table public.knowledge_articles enable row level security;

drop policy if exists "Users read ticket messages through visible tickets" on public.ticket_messages;
create policy "Users read ticket messages through visible tickets"
on public.ticket_messages for select
to authenticated
using (
  exists (
    select 1 from public.support_tickets st
    where st.id = ticket_messages.ticket_id
      and st.company_id = public.current_company_id()
      and (
        public.current_role() in ('admin', 'support_agent')
        or st.created_by = auth.uid()
      )
  )
);

drop policy if exists "Users create ticket messages through visible tickets" on public.ticket_messages;
create policy "Users create ticket messages through visible tickets"
on public.ticket_messages for insert
to authenticated
with check (
  user_id = auth.uid()
  and exists (
    select 1 from public.support_tickets st
    where st.id = ticket_messages.ticket_id
      and st.company_id = public.current_company_id()
      and (
        public.current_role() in ('admin', 'support_agent')
        or st.created_by = auth.uid()
      )
  )
);

drop policy if exists "Published knowledge readable in company" on public.knowledge_articles;
create policy "Published knowledge readable in company"
on public.knowledge_articles for select
to authenticated
using (
  is_published = true
  and (company_id is null or company_id = public.current_company_id())
);

drop policy if exists "Internal users manage knowledge articles" on public.knowledge_articles;
create policy "Internal users manage knowledge articles"
on public.knowledge_articles for all
to authenticated
using (company_id = public.current_company_id() and public.is_internal())
with check (company_id = public.current_company_id() and public.is_internal());

create table if not exists public.withdrawal_requests (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  partner_id uuid not null references public.referral_partners(id) on delete cascade,
  amount numeric(12,2) not null,
  currency text not null default 'USD',
  payment_method text not null default 'bank_transfer',
  account_details jsonb not null default '{}'::jsonb,
  status text not null default 'requested',
  notes text,
  processed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.withdrawal_requests enable row level security;

drop policy if exists "Partners read own withdrawals" on public.withdrawal_requests;
create policy "Partners read own withdrawals"
on public.withdrawal_requests for select
to authenticated
using (
  exists (
    select 1 from public.referral_partners rp
    where rp.id = withdrawal_requests.partner_id
      and rp.profile_id = auth.uid()
  )
  or (company_id = public.current_company_id() and public.is_admin())
);

drop policy if exists "Partners create own withdrawals" on public.withdrawal_requests;
create policy "Partners create own withdrawals"
on public.withdrawal_requests for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and exists (
    select 1 from public.referral_partners rp
    where rp.id = withdrawal_requests.partner_id
      and rp.profile_id = auth.uid()
  )
);

drop policy if exists "Admins manage withdrawals" on public.withdrawal_requests;
create policy "Admins manage withdrawals"
on public.withdrawal_requests for update
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());
