-- Kurchu V1 service catalog and booking flow.
-- Run after 0009_team_management.sql.

create table if not exists public.services (
  id uuid primary key default gen_random_uuid(),
  company_id uuid references public.companies(id) on delete cascade,
  name text not null,
  description text not null,
  category text not null default 'Custom',
  starting_price numeric(12,2) not null default 0,
  currency text not null default 'USD' references public.currencies(code),
  delivery_days int not null default 14,
  included jsonb not null default '[]'::jsonb,
  faqs jsonb not null default '[]'::jsonb,
  portfolio jsonb not null default '[]'::jsonb,
  is_active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.service_packages (
  id uuid primary key default gen_random_uuid(),
  service_id uuid not null references public.services(id) on delete cascade,
  name text not null,
  description text,
  price numeric(12,2) not null default 0,
  currency text not null default 'USD' references public.currencies(code),
  delivery_days int not null default 14,
  features jsonb not null default '[]'::jsonb,
  is_recommended boolean not null default false,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete cascade,
  client_id uuid references public.clients(id) on delete set null,
  service_id uuid references public.services(id) on delete set null,
  package_id uuid references public.service_packages(id) on delete set null,
  assigned_agent uuid references public.profiles(id) on delete set null,
  preferred_date date not null,
  preferred_time text not null,
  timezone text not null default 'Asia/Karachi',
  meeting_mode text not null default 'video',
  notes text,
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'completed', 'cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_services_company_active on public.services(company_id, is_active, sort_order);
create index if not exists idx_service_packages_service on public.service_packages(service_id, sort_order);
create index if not exists idx_bookings_company_date on public.bookings(company_id, preferred_date desc);
create index if not exists idx_bookings_client on public.bookings(client_id, preferred_date desc);

drop trigger if exists touch_services_updated_at on public.services;
create trigger touch_services_updated_at
before update on public.services
for each row execute function public.set_updated_at();

drop trigger if exists touch_service_packages_updated_at on public.service_packages;
create trigger touch_service_packages_updated_at
before update on public.service_packages
for each row execute function public.set_updated_at();

drop trigger if exists touch_bookings_updated_at on public.bookings;
create trigger touch_bookings_updated_at
before update on public.bookings
for each row execute function public.set_updated_at();

alter table public.services enable row level security;
alter table public.service_packages enable row level security;
alter table public.bookings enable row level security;

do $$
declare
  tbl text;
  pol text;
begin
  foreach tbl in array array['services', 'service_packages', 'bookings']
  loop
    for pol in select policyname from pg_policies where schemaname = 'public' and tablename = tbl
    loop
      execute format('drop policy if exists %I on public.%I', pol, tbl);
    end loop;
  end loop;
end $$;

create policy "Active services readable"
on public.services for select
to authenticated
using (is_active = true and (company_id is null or company_id = public.current_company_id()));

create policy "Admins manage services"
on public.services for all
to authenticated
using (company_id = public.current_company_id() and public.is_admin())
with check (company_id = public.current_company_id() and public.is_admin());

create policy "Packages readable through active services"
on public.service_packages for select
to authenticated
using (
  exists (
    select 1 from public.services s
    where s.id = service_packages.service_id
      and s.is_active = true
      and (s.company_id is null or s.company_id = public.current_company_id())
  )
);

create policy "Admins manage service packages"
on public.service_packages for all
to authenticated
using (
  exists (
    select 1 from public.services s
    where s.id = service_packages.service_id
      and s.company_id = public.current_company_id()
      and public.is_admin()
  )
)
with check (
  exists (
    select 1 from public.services s
    where s.id = service_packages.service_id
      and s.company_id = public.current_company_id()
      and public.is_admin()
  )
);

create policy "Users read own or company bookings"
on public.bookings for select
to authenticated
using (
  company_id = public.current_company_id()
  and (
    public.is_internal()
    or exists (
      select 1 from public.clients c
      where c.id = bookings.client_id
        and c.profile_id = auth.uid()
    )
  )
);

create policy "Users create company bookings"
on public.bookings for insert
to authenticated
with check (company_id = public.current_company_id());

drop policy if exists "Users create service catalog leads" on public.leads;
create policy "Users create service catalog leads"
on public.leads for insert
to authenticated
with check (
  company_id = public.current_company_id()
  and source = 'service_catalog'
);

create policy "Users cancel own bookings and internal manage"
on public.bookings for update
to authenticated
using (
  company_id = public.current_company_id()
  and (
    public.is_internal()
    or exists (
      select 1 from public.clients c
      where c.id = bookings.client_id
        and c.profile_id = auth.uid()
    )
  )
)
with check (
  company_id = public.current_company_id()
  and (
    public.is_internal()
    or exists (
      select 1 from public.clients c
      where c.id = bookings.client_id
        and c.profile_id = auth.uid()
    )
  )
);

with company as (
  select id from public.companies where slug = 'kurchu' limit 1
), seeded_services as (
  insert into public.services (
    company_id, name, description, category, starting_price, currency,
    delivery_days, included, faqs, portfolio, is_active, sort_order
  )
  select
    company.id,
    seed.name,
    seed.description,
    seed.category,
    seed.starting_price,
    'USD',
    seed.delivery_days,
    seed.included::jsonb,
    seed.faqs::jsonb,
    seed.portfolio::jsonb,
    true,
    seed.sort_order
  from company
  cross join (
    values
      (
        'Mobile App Development',
        'Flutter and native-feeling apps for clients, teams, bookings, payments, and operations.',
        'Mobile App',
        2500,
        30,
        '["Product strategy","UI/UX screens","Flutter app build","Supabase backend","Play Store release support"]',
        '[{"question":"Can you build Android and iOS together?","answer":"Yes. Flutter lets us ship both platforms from one codebase."},{"question":"Do you include backend setup?","answer":"Yes, Supabase setup can be included in Growth and Premium packages."}]',
        '["Client portal app","Delivery tracking app","Booking app"]',
        1
      ),
      (
        'Web App and Dashboard',
        'Responsive web apps, admin panels, CRM portals, and SaaS dashboards built for daily operations.',
        'Web',
        1800,
        21,
        '["Responsive UI","Admin dashboard","Role-based access","Database integration","Deployment support"]',
        '[{"question":"Can this connect to my existing tools?","answer":"Yes. We plan integrations after the discovery call."}]',
        '["CRM dashboard","Analytics portal","Admin console"]',
        2
      ),
      (
        'SEO Growth System',
        'Technical SEO, content structure, and local search foundations for service businesses.',
        'SEO',
        750,
        14,
        '["Technical audit","Keyword map","On-page fixes","Content plan","Monthly reporting"]',
        '[{"question":"How long before results?","answer":"Technical gains can show quickly, while ranking growth usually takes 2-3 months."}]',
        '["Local SEO campaign","Technical SEO cleanup","Content cluster plan"]',
        3
      ),
      (
        'Brand Identity Package',
        'Logo direction, brand colors, social templates, and a polished digital identity system.',
        'Branding',
        950,
        10,
        '["Brand discovery","Logo concepts","Color and type system","Social templates","Brand guide"]',
        '[{"question":"Do I get editable files?","answer":"Yes, source and export files are included."}]',
        '["Startup identity","Agency refresh","Product launch kit"]',
        4
      )
  ) as seed(name, description, category, starting_price, delivery_days, included, faqs, portfolio, sort_order)
  on conflict do nothing
  returning id, name
)
insert into public.service_packages (
  service_id, name, description, price, currency, delivery_days,
  features, is_recommended, sort_order
)
select
  s.id,
  pkg.name,
  pkg.description,
  pkg.price,
  'USD',
  pkg.delivery_days,
  pkg.features::jsonb,
  pkg.is_recommended,
  pkg.sort_order
from public.services s
join company c on c.id = s.company_id
cross join lateral (
  values
    ('Starter', 'Focused launch scope for the essentials.', greatest(s.starting_price, 500), s.delivery_days, '["Discovery call","Core setup","Launch checklist"]', false, 1),
    ('Growth', 'Most balanced package for serious delivery.', s.starting_price * 1.8, s.delivery_days + 10, '["Everything in Starter","Custom workflow","Priority support","Handover session"]', true, 2),
    ('Premium', 'Deep build with advanced support and polish.', s.starting_price * 3.0, s.delivery_days + 20, '["Everything in Growth","Advanced automation","Analytics setup","30-day support"]', false, 3)
) as pkg(name, description, price, delivery_days, features, is_recommended, sort_order)
where not exists (
  select 1 from public.service_packages sp where sp.service_id = s.id
);

select 'Kurchu services and bookings ready' as status;
