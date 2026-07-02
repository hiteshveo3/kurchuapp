-- Phase 31: make real Supabase signup usable without manual profile/client setup.

create or replace function public.kurchu_default_company_id()
returns uuid
language sql
stable
as $$
  select id from public.companies where slug = 'kurchu' limit 1
$$;

create or replace function public.kurchu_referral_code(seed uuid)
returns text
language sql
stable
as $$
  select 'KUR-' || upper(substr(replace(seed::text, '-', ''), 1, 8))
$$;

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  company uuid;
  requested_role text;
  profile_name text;
  profile_phone text;
begin
  company := public.kurchu_default_company_id();
  if company is null then
    return new;
  end if;

  requested_role := coalesce(new.raw_user_meta_data->>'role', 'client');
  if requested_role not in (
    'admin',
    'sales_agent',
    'project_manager',
    'team_member',
    'support_agent',
    'client',
    'referral_partner'
  ) then
    requested_role := 'client';
  end if;

  profile_name := nullif(trim(coalesce(new.raw_user_meta_data->>'name', '')), '');
  profile_phone := nullif(trim(coalesce(new.raw_user_meta_data->>'phone', '')), '');

  insert into public.profiles (
    id,
    company_id,
    full_name,
    email,
    phone,
    role,
    avatar_url,
    is_active
  )
  values (
    new.id,
    company,
    coalesce(profile_name, split_part(coalesce(new.email, 'Kurchu User'), '@', 1)),
    lower(coalesce(new.email, '')),
    profile_phone,
    requested_role,
    nullif(new.raw_user_meta_data->>'avatar_url', ''),
    true
  )
  on conflict (id) do update
  set full_name = excluded.full_name,
      email = excluded.email,
      phone = excluded.phone,
      role = excluded.role,
      avatar_url = coalesce(public.profiles.avatar_url, excluded.avatar_url),
      is_active = true,
      updated_at = now();

  if requested_role = 'client' then
    insert into public.clients (
      company_id,
      profile_id,
      name,
      email,
      phone,
      status
    )
    values (
      company,
      new.id,
      coalesce(profile_name, split_part(coalesce(new.email, 'Customer'), '@', 1)),
      lower(coalesce(new.email, '')),
      profile_phone,
      'active'
    )
    on conflict do nothing;
  elsif requested_role = 'referral_partner' then
    insert into public.referral_partners (
      company_id,
      profile_id,
      referral_code,
      status
    )
    values (
      company,
      new.id,
      public.kurchu_referral_code(new.id),
      'active'
    )
    on conflict do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_kurchu_profile on auth.users;
create trigger on_auth_user_created_kurchu_profile
after insert on auth.users
for each row execute function public.handle_new_auth_user();

create unique index if not exists idx_clients_profile_unique
on public.clients(profile_id)
where profile_id is not null;

create unique index if not exists idx_referral_partners_profile_unique
on public.referral_partners(profile_id)
where profile_id is not null;

insert into public.profiles (
  id,
  company_id,
  full_name,
  email,
  phone,
  role,
  avatar_url,
  is_active
)
select
  u.id,
  c.id,
  coalesce(
    nullif(trim(u.raw_user_meta_data->>'name'), ''),
    split_part(coalesce(u.email, 'Kurchu User'), '@', 1)
  ),
  lower(coalesce(u.email, '')),
  nullif(trim(coalesce(u.raw_user_meta_data->>'phone', '')), ''),
  case
    when u.raw_user_meta_data->>'role' in (
      'admin',
      'sales_agent',
      'project_manager',
      'team_member',
      'support_agent',
      'client',
      'referral_partner'
    ) then u.raw_user_meta_data->>'role'
    else 'client'
  end,
  nullif(u.raw_user_meta_data->>'avatar_url', ''),
  true
from auth.users u
cross join public.companies c
where c.slug = 'kurchu'
  and not exists (select 1 from public.profiles p where p.id = u.id);

insert into public.clients (company_id, profile_id, name, email, phone, status)
select p.company_id, p.id, p.full_name, p.email, p.phone, 'active'
from public.profiles p
where p.role = 'client'
  and not exists (
    select 1 from public.clients c where c.profile_id = p.id
  );

insert into public.referral_partners (
  company_id,
  profile_id,
  referral_code,
  status
)
select
  p.company_id,
  p.id,
  public.kurchu_referral_code(p.id),
  'active'
from public.profiles p
where p.role = 'referral_partner'
  and not exists (
    select 1 from public.referral_partners rp where rp.profile_id = p.id
  );
