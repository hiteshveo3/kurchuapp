-- Phase 33: collect and persist detailed signup/onboarding data.

alter table public.profiles
  add column if not exists city text,
  add column if not exists preferred_contact text,
  add column if not exists onboarding_completed boolean not null default false;

alter table public.clients
  add column if not exists website_url text,
  add column if not exists service_interest text,
  add column if not exists budget_range text,
  add column if not exists project_brief text,
  add column if not exists preferred_contact text,
  add column if not exists onboarding_completed boolean not null default false;

alter table public.referral_partners
  add column if not exists city text,
  add column if not exists website_url text,
  add column if not exists audience_description text,
  add column if not exists preferred_payout_method text,
  add column if not exists notes text,
  add column if not exists onboarding_completed boolean not null default false,
  add column if not exists updated_at timestamptz not null default now();

drop trigger if exists touch_referral_partners_updated_at on public.referral_partners;
create trigger touch_referral_partners_updated_at
before update on public.referral_partners
for each row execute function public.touch_updated_at();

create unique index if not exists idx_clients_profile_unique
on public.clients(profile_id)
where profile_id is not null;

create unique index if not exists idx_referral_partners_profile_unique
on public.referral_partners(profile_id)
where profile_id is not null;

drop policy if exists "Clients update own client profile" on public.clients;
create policy "Clients update own client profile"
on public.clients for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());

drop policy if exists "Partners update own partner row" on public.referral_partners;
create policy "Partners update own partner row"
on public.referral_partners for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());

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
  profile_city text;
  preferred_contact text;
  company_name text;
  website_url text;
  service_interest text;
  budget_range text;
  project_brief text;
  audience_description text;
  preferred_payout_method text;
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
  profile_city := nullif(trim(coalesce(new.raw_user_meta_data->>'city', '')), '');
  preferred_contact := nullif(trim(coalesce(new.raw_user_meta_data->>'preferred_contact', '')), '');
  company_name := nullif(trim(coalesce(new.raw_user_meta_data->>'company_name', '')), '');
  website_url := nullif(trim(coalesce(new.raw_user_meta_data->>'website_url', '')), '');
  service_interest := nullif(trim(coalesce(new.raw_user_meta_data->>'service_interest', '')), '');
  budget_range := nullif(trim(coalesce(new.raw_user_meta_data->>'budget_range', '')), '');
  project_brief := nullif(trim(coalesce(new.raw_user_meta_data->>'project_brief', '')), '');
  audience_description := nullif(trim(coalesce(new.raw_user_meta_data->>'audience_description', '')), '');
  preferred_payout_method := nullif(trim(coalesce(new.raw_user_meta_data->>'preferred_payout_method', '')), '');

  insert into public.profiles (
    id,
    company_id,
    full_name,
    email,
    phone,
    role,
    avatar_url,
    city,
    preferred_contact,
    onboarding_completed,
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
    profile_city,
    preferred_contact,
    requested_role in ('client', 'referral_partner'),
    true
  )
  on conflict (id) do update
  set full_name = excluded.full_name,
      email = excluded.email,
      phone = excluded.phone,
      role = excluded.role,
      avatar_url = coalesce(public.profiles.avatar_url, excluded.avatar_url),
      city = coalesce(excluded.city, public.profiles.city),
      preferred_contact = coalesce(excluded.preferred_contact, public.profiles.preferred_contact),
      onboarding_completed = public.profiles.onboarding_completed or excluded.onboarding_completed,
      is_active = true,
      updated_at = now();

  if requested_role = 'client' then
    insert into public.clients (
      company_id,
      profile_id,
      name,
      company_name,
      email,
      phone,
      country,
      status,
      notes,
      website_url,
      service_interest,
      budget_range,
      project_brief,
      preferred_contact,
      onboarding_completed
    )
    values (
      company,
      new.id,
      coalesce(profile_name, split_part(coalesce(new.email, 'Customer'), '@', 1)),
      company_name,
      lower(coalesce(new.email, '')),
      profile_phone,
      profile_city,
      'active',
      project_brief,
      website_url,
      service_interest,
      budget_range,
      project_brief,
      preferred_contact,
      true
    )
    on conflict (profile_id) where profile_id is not null do update
    set name = excluded.name,
        company_name = coalesce(excluded.company_name, public.clients.company_name),
        email = excluded.email,
        phone = excluded.phone,
        country = coalesce(excluded.country, public.clients.country),
        notes = coalesce(excluded.notes, public.clients.notes),
        website_url = coalesce(excluded.website_url, public.clients.website_url),
        service_interest = coalesce(excluded.service_interest, public.clients.service_interest),
        budget_range = coalesce(excluded.budget_range, public.clients.budget_range),
        project_brief = coalesce(excluded.project_brief, public.clients.project_brief),
        preferred_contact = coalesce(excluded.preferred_contact, public.clients.preferred_contact),
        onboarding_completed = true,
        updated_at = now();
  elsif requested_role = 'referral_partner' then
    insert into public.referral_partners (
      company_id,
      profile_id,
      referral_code,
      status,
      city,
      website_url,
      audience_description,
      preferred_payout_method,
      notes,
      onboarding_completed
    )
    values (
      company,
      new.id,
      public.kurchu_referral_code(new.id),
      'active',
      profile_city,
      website_url,
      audience_description,
      preferred_payout_method,
      preferred_contact,
      true
    )
    on conflict (profile_id) where profile_id is not null do update
    set city = coalesce(excluded.city, public.referral_partners.city),
        website_url = coalesce(excluded.website_url, public.referral_partners.website_url),
        audience_description = coalesce(excluded.audience_description, public.referral_partners.audience_description),
        preferred_payout_method = coalesce(excluded.preferred_payout_method, public.referral_partners.preferred_payout_method),
        notes = coalesce(excluded.notes, public.referral_partners.notes),
        onboarding_completed = true,
        updated_at = now();
  end if;

  return new;
end;
$$;
