alter table public.ai_pending_drafts
add column if not exists content jsonb not null default '{}'::jsonb;

create table if not exists public.notification_dispatches (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null references public.notifications(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'sent', 'failed')),
  attempts int not null default 0,
  error text,
  provider_message_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (notification_id)
);

create index if not exists idx_notification_dispatches_status
on public.notification_dispatches(status, created_at);

drop trigger if exists touch_notification_dispatches_updated_at on public.notification_dispatches;
create trigger touch_notification_dispatches_updated_at
before update on public.notification_dispatches
for each row execute function public.set_updated_at();

alter table public.notification_dispatches enable row level security;

drop policy if exists "Users read own notification dispatches" on public.notification_dispatches;
create policy "Users read own notification dispatches"
on public.notification_dispatches for select
to authenticated
using (recipient_id = auth.uid());

drop policy if exists "Admins manage notification dispatches" on public.notification_dispatches;
create policy "Admins manage notification dispatches"
on public.notification_dispatches for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

create or replace function public.queue_notification_dispatch()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  master_enabled boolean;
  category_enabled boolean;
begin
  if new.recipient_id is null then
    return new;
  end if;

  select coalesce(
    (select ns.push_enabled
     from public.notification_settings ns
     where ns.profile_id = new.recipient_id and ns.category = 'master'
     limit 1),
    true
  ) into master_enabled;

  select coalesce(
    (select ns.push_enabled
     from public.notification_settings ns
     where ns.profile_id = new.recipient_id and ns.category = new.type
     limit 1),
    true
  ) into category_enabled;

  if master_enabled and category_enabled and exists (
    select 1
    from public.notification_devices nd
    where nd.profile_id = new.recipient_id
  ) then
    insert into public.notification_dispatches (notification_id, recipient_id)
    values (new.id, new.recipient_id)
    on conflict (notification_id) do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists queue_notification_dispatch_after_insert on public.notifications;
create trigger queue_notification_dispatch_after_insert
after insert on public.notifications
for each row execute function public.queue_notification_dispatch();

create or replace function public.storage_company_id(object_name text)
returns uuid
language plpgsql
stable
as $$
declare
  first_segment text;
begin
  first_segment := (storage.foldername(object_name))[1];
  if first_segment ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
    return first_segment::uuid;
  end if;
  return null;
end;
$$;

drop policy if exists "Public read avatars" on storage.objects;
create policy "Public read avatars"
on storage.objects for select
to public
using (bucket_id = 'avatars');

drop policy if exists "Authenticated upload avatars" on storage.objects;
create policy "Authenticated upload avatars"
on storage.objects for insert
to authenticated
with check (bucket_id = 'avatars');

drop policy if exists "Company users read Kurchu storage" on storage.objects;
create policy "Company users read Kurchu storage"
on storage.objects for select
to authenticated
using (
  bucket_id in ('documents', 'project-files', 'chat-attachments', 'voice-notes')
  and public.storage_company_id(name) = public.current_company_id()
);

drop policy if exists "Company users upload Kurchu storage" on storage.objects;
create policy "Company users upload Kurchu storage"
on storage.objects for insert
to authenticated
with check (
  bucket_id in ('documents', 'project-files', 'chat-attachments', 'voice-notes')
  and public.storage_company_id(name) = public.current_company_id()
);

drop policy if exists "Company users update Kurchu storage" on storage.objects;
create policy "Company users update Kurchu storage"
on storage.objects for update
to authenticated
using (
  bucket_id in ('documents', 'project-files', 'chat-attachments', 'voice-notes')
  and public.storage_company_id(name) = public.current_company_id()
)
with check (
  bucket_id in ('documents', 'project-files', 'chat-attachments', 'voice-notes')
  and public.storage_company_id(name) = public.current_company_id()
);

drop policy if exists "Company users delete Kurchu storage" on storage.objects;
create policy "Company users delete Kurchu storage"
on storage.objects for delete
to authenticated
using (
  bucket_id in ('documents', 'project-files', 'chat-attachments', 'voice-notes')
  and public.storage_company_id(name) = public.current_company_id()
);
