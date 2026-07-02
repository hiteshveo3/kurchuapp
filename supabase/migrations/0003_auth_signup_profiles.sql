-- Kurchu V1 signup automation.
-- Run after 0001_initial_kurchu_schema.sql.

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  target_company_id uuid;
  requested_role text;
  safe_role text;
  full_name text;
  phone_number text;
  referral_code_value text;
begin
  select id into target_company_id
  from public.companies
  where slug = 'kurchu'
  limit 1;

  if target_company_id is null then
    return new;
  end if;

  requested_role := coalesce(new.raw_user_meta_data->>'role', 'client');
  safe_role := case
    when requested_role in ('client', 'referral_partner') then requested_role
    else 'client'
  end;
  full_name := nullif(trim(coalesce(
    new.raw_user_meta_data->>'name',
    new.raw_user_meta_data->>'full_name',
    split_part(coalesce(new.email, ''), '@', 1),
    'Kurchu User'
  )), '');
  phone_number := nullif(trim(coalesce(new.raw_user_meta_data->>'phone', '')), '');

  insert into public.profiles (
    id,
    company_id,
    full_name,
    email,
    phone,
    role,
    is_active
  )
  values (
    new.id,
    target_company_id,
    coalesce(full_name, 'Kurchu User'),
    lower(coalesce(new.email, '')),
    phone_number,
    safe_role,
    true
  )
  on conflict (id) do update
  set company_id = excluded.company_id,
      full_name = excluded.full_name,
      email = excluded.email,
      phone = excluded.phone,
      role = excluded.role,
      is_active = true,
      updated_at = now();

  if safe_role = 'client' then
    insert into public.clients (
      company_id,
      profile_id,
      name,
      email,
      phone,
      status
    )
    values (
      target_company_id,
      new.id,
      coalesce(full_name, 'Kurchu Client'),
      lower(coalesce(new.email, '')),
      phone_number,
      'active'
    )
    on conflict do nothing;
  end if;

  if safe_role = 'referral_partner' then
    referral_code_value := upper('KRC-' || substring(replace(new.id::text, '-', '') from 1 for 8));

    insert into public.referral_partners (
      company_id,
      profile_id,
      referral_code,
      status
    )
    values (
      target_company_id,
      new.id,
      referral_code_value,
      'active'
    )
    on conflict do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_auth_user();

insert into public.profiles (
  id,
  company_id,
  full_name,
  email,
  phone,
  role,
  is_active
)
select
  u.id,
  c.id,
  coalesce(
    nullif(trim(u.raw_user_meta_data->>'name'), ''),
    nullif(trim(u.raw_user_meta_data->>'full_name'), ''),
    split_part(coalesce(u.email, ''), '@', 1),
    'Kurchu User'
  ),
  lower(coalesce(u.email, '')),
  nullif(trim(coalesce(u.raw_user_meta_data->>'phone', '')), ''),
  case
    when coalesce(u.raw_user_meta_data->>'role', 'client') in ('client', 'referral_partner')
      then coalesce(u.raw_user_meta_data->>'role', 'client')
    else 'client'
  end,
  true
from auth.users u
cross join public.companies c
where c.slug = 'kurchu'
  and not exists (
    select 1 from public.profiles p
    where p.id = u.id
  )
on conflict (id) do nothing;

insert into public.clients (
  company_id,
  profile_id,
  name,
  email,
  phone,
  status
)
select
  p.company_id,
  p.id,
  p.full_name,
  p.email,
  p.phone,
  'active'
from public.profiles p
where p.role = 'client'
  and not exists (
    select 1 from public.clients c
    where c.profile_id = p.id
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
  upper('KRC-' || substring(replace(p.id::text, '-', '') from 1 for 8)),
  'active'
from public.profiles p
where p.role = 'referral_partner'
  and not exists (
    select 1 from public.referral_partners rp
    where rp.profile_id = p.id
  )
on conflict do nothing;

select 'Kurchu signup automation ready' as status;
