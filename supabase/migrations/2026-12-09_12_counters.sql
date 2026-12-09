-- Counters the account holder can see, and nobody else.
-- Nothing here is computed in the app: a count is a row in these tables.

create table if not exists public.profile_views (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles (id) on delete cascade,
  viewer_id uuid references public.profiles (id) on delete set null,
  viewed_at timestamptz not null default now()
);

create index if not exists profile_views_profile_idx
  on public.profile_views (profile_id, viewed_at desc);

create table if not exists public.proposal_views (
  id uuid primary key default gen_random_uuid(),
  proposal_id uuid not null,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  viewer_id uuid references public.profiles (id) on delete set null,
  viewed_at timestamptz not null default now()
);

create index if not exists proposal_views_owner_idx
  on public.proposal_views (owner_id, viewed_at desc);

alter table public.profile_views enable row level security;
alter table public.proposal_views enable row level security;

drop policy if exists profile_views_insert on public.profile_views;
create policy profile_views_insert on public.profile_views
  for insert to authenticated with check (true);

drop policy if exists profile_views_read on public.profile_views;
create policy profile_views_read on public.profile_views
  for select to authenticated using (profile_id = auth.uid());

drop policy if exists proposal_views_insert on public.proposal_views;
create policy proposal_views_insert on public.proposal_views
  for insert to authenticated with check (true);

drop policy if exists proposal_views_read on public.proposal_views;
create policy proposal_views_read on public.proposal_views
  for select to authenticated using (owner_id = auth.uid());

create or replace function public.my_profile_views()
returns integer
language sql
security definer
set search_path = public
as $$
  select count(*)::int from public.profile_views where profile_id = auth.uid();
$$;

create or replace function public.my_proposal_views()
returns integer
language sql
security definer
set search_path = public
as $$
  select count(*)::int from public.proposal_views where owner_id = auth.uid();
$$;

grant execute on function public.my_profile_views() to authenticated;
grant execute on function public.my_proposal_views() to authenticated;
