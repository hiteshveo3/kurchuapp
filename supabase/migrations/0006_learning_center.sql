create table if not exists public.learning_guides (
  id uuid primary key default gen_random_uuid(),
  company_id uuid references public.companies(id) on delete cascade,
  category text not null,
  type text not null check (type in ('article', 'video')),
  title text not null,
  description text,
  content_markdown text,
  video_url text,
  thumbnail_url text,
  duration_text text,
  is_featured boolean not null default false,
  is_published boolean not null default true,
  sort_order int not null default 0,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists touch_learning_guides_updated_at on public.learning_guides;
create trigger touch_learning_guides_updated_at
before update on public.learning_guides
for each row execute function public.set_updated_at();

create index if not exists idx_learning_guides_category
on public.learning_guides(company_id, category, type);

create table if not exists public.learning_feedback (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null references public.learning_guides(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  is_helpful boolean not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (guide_id, profile_id)
);

drop trigger if exists touch_learning_feedback_updated_at on public.learning_feedback;
create trigger touch_learning_feedback_updated_at
before update on public.learning_feedback
for each row execute function public.set_updated_at();

alter table public.learning_guides enable row level security;
alter table public.learning_feedback enable row level security;

drop policy if exists "Authenticated users read learning guides" on public.learning_guides;
create policy "Authenticated users read learning guides"
on public.learning_guides for select
to authenticated
using (
  is_published
  and (company_id is null or company_id = public.current_company_id())
);

drop policy if exists "Internal users manage learning guides" on public.learning_guides;
create policy "Internal users manage learning guides"
on public.learning_guides for all
to authenticated
using (
  (company_id is null or company_id = public.current_company_id())
  and public.is_internal()
)
with check (
  (company_id is null or company_id = public.current_company_id())
  and public.is_internal()
);

drop policy if exists "Users read own learning feedback" on public.learning_feedback;
create policy "Users read own learning feedback"
on public.learning_feedback for select
to authenticated
using (profile_id = auth.uid());

drop policy if exists "Users submit learning feedback" on public.learning_feedback;
create policy "Users submit learning feedback"
on public.learning_feedback for insert
to authenticated
with check (profile_id = auth.uid());

drop policy if exists "Users update own learning feedback" on public.learning_feedback;
create policy "Users update own learning feedback"
on public.learning_feedback for update
to authenticated
using (profile_id = auth.uid())
with check (profile_id = auth.uid());
