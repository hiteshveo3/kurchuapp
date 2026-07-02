alter table public.notifications
add column if not exists type text not null default 'general';

create index if not exists idx_notifications_recipient_type
on public.notifications(recipient_id, type, created_at desc);

create table if not exists public.notification_settings (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  category text not null,
  push_enabled boolean not null default true,
  email_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (profile_id, category)
);

drop trigger if exists touch_notification_settings_updated_at on public.notification_settings;
create trigger touch_notification_settings_updated_at
before update on public.notification_settings
for each row execute function public.set_updated_at();

alter table public.notification_settings enable row level security;

drop policy if exists "Users read own notification settings" on public.notification_settings;
create policy "Users read own notification settings"
on public.notification_settings for select
to authenticated
using (profile_id = auth.uid());

drop policy if exists "Users create own notification settings" on public.notification_settings;
create policy "Users create own notification settings"
on public.notification_settings for insert
to authenticated
with check (profile_id = auth.uid());

drop policy if exists "Users update own notification settings" on public.notification_settings;
create policy "Users update own notification settings"
on public.notification_settings for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());
