-- 2026-12-08_02_settings_expansion.sql
-- Everything the new settings screen needs that the schema cannot hold yet.
-- Written to be re-runnable: every statement is guarded.
--
-- Depends on 2026-12-08_01_account_type.sql for account_type / specialty /
-- work_kind / years_experience / city. Those columns are referenced below
-- only inside `if not exists` guards, so this file also runs alone.

-- ── 1. profiles: open to work ───────────────────────────────────────────────
alter table public.profiles
  add column if not exists open_to_work           boolean not null default false,
  add column if not exists work_kind              text,
  add column if not exists expected_salary_min    integer,
  add column if not exists salary_currency        text not null default 'EGP',
  add column if not exists open_to_remote         boolean not null default true,
  add column if not exists open_to_relocation     boolean not null default false;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'profiles_work_kind_check'
  ) then
    alter table public.profiles
      add constraint profiles_work_kind_check
      check (work_kind is null or work_kind in
        ('full_time', 'part_time', 'freelance', 'internship', 'contract'));
  end if;
  if not exists (
    select 1 from pg_constraint where conname = 'profiles_salary_check'
  ) then
    alter table public.profiles
      add constraint profiles_salary_check
      check (expected_salary_min is null or expected_salary_min >= 0);
  end if;
end $$;

-- ── 2. profiles: visibility ─────────────────────────────────────────────────
alter table public.profiles
  add column if not exists invisible_mode       boolean not null default false,
  add column if not exists appear_in_search     boolean not null default true,
  add column if not exists show_email           boolean not null default false,
  add column if not exists show_activity        boolean not null default true,
  add column if not exists pinned_project_ids   uuid[]  not null default '{}';

-- ── 3. profiles: verification ───────────────────────────────────────────────
alter table public.profiles
  add column if not exists verification_status      text not null default 'none',
  add column if not exists verification_proof_path  text,
  add column if not exists verification_note        text,
  add column if not exists verification_requested_at timestamptz,
  add column if not exists verification_reviewed_at  timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'profiles_verification_status_check'
  ) then
    alter table public.profiles
      add constraint profiles_verification_status_check
      check (verification_status in ('none', 'pending', 'approved', 'rejected'));
  end if;
end $$;

-- ── 4. profiles: streak reminder ────────────────────────────────────────────
alter table public.profiles
  add column if not exists streak_reminder_time time not null default '20:00',
  add column if not exists streak_reminder_on   boolean not null default true;

-- ── 5. profile views ────────────────────────────────────────────────────────
-- One row per viewer per day. `invisible_mode` is enforced on insert, so a
-- hidden viewer never writes a row at all.
create table if not exists public.profile_views (
  id          uuid primary key default gen_random_uuid(),
  viewer_id   uuid not null references public.profiles(id) on delete cascade,
  viewed_id   uuid not null references public.profiles(id) on delete cascade,
  viewed_on   date not null default current_date,
  created_at  timestamptz not null default now(),
  constraint profile_views_no_self check (viewer_id <> viewed_id),
  unique (viewer_id, viewed_id, viewed_on)
);

create index if not exists profile_views_viewed_idx
  on public.profile_views (viewed_id, created_at desc);

alter table public.profile_views enable row level security;

grant select, insert on public.profile_views to authenticated;

drop policy if exists profile_views_insert on public.profile_views;
create policy profile_views_insert on public.profile_views
  for insert to authenticated
  with check (
    viewer_id = auth.uid()
    and exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.invisible_mode = false
    )
  );

-- You see who viewed you; you never read someone else's view rows.
drop policy if exists profile_views_select on public.profile_views;
create policy profile_views_select on public.profile_views
  for select to authenticated
  using (viewed_id = auth.uid());

-- ── 6. verification proof bucket ────────────────────────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('verification', 'verification', false, 10485760,
        array['image/png', 'image/jpeg', 'image/webp', 'application/pdf'])
on conflict (id) do nothing;

drop policy if exists verification_insert on storage.objects;
create policy verification_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'verification'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists verification_select on storage.objects;
create policy verification_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'verification'
    and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin())
  );

-- ── 7. grants ───────────────────────────────────────────────────────────────
-- profiles is column-level granted, so each new column needs naming.
grant update (
  open_to_work, work_kind, expected_salary_min, salary_currency,
  open_to_remote, open_to_relocation,
  invisible_mode, appear_in_search, show_email, show_activity,
  pinned_project_ids,
  verification_proof_path, verification_note, verification_requested_at,
  streak_reminder_time, streak_reminder_on
) on public.profiles to authenticated;

-- status and reviewed_at are server-side only: a client may ask, not approve.
revoke update (verification_status, verification_reviewed_at)
  on public.profiles from authenticated;

grant select (
  open_to_work, work_kind, expected_salary_min, salary_currency,
  open_to_remote, open_to_relocation,
  invisible_mode, appear_in_search, show_email, show_activity,
  pinned_project_ids,
  verification_status, streak_reminder_time, streak_reminder_on
) on public.profiles to authenticated;

-- ── 8. search respects appear_in_search ─────────────────────────────────────
-- No search function exists yet. This one returns only the public card of a
-- profile plus the fields a person result shows, so a private profile is
-- findable by name without leaking its bio.
create or replace function public.search_profiles(q text, lim int default 20)
returns table (
  id                  uuid,
  username            text,
  display_name        text,
  avatar_path         text,
  is_private          boolean,
  verification_status text,
  skills              text[]
)
language sql
security definer
set search_path = public
stable
as $$
  select p.id, p.username, p.display_name, p.avatar_path, p.is_private,
         p.verification_status, p.skills
  from public.profiles p
  where p.appear_in_search
    and q is not null
    and length(btrim(q)) > 0
    and (
      p.username ilike '%' || btrim(q) || '%'
      or p.display_name ilike '%' || btrim(q) || '%'
      or exists (
        select 1 from unnest(p.skills) s
        where s ilike '%' || btrim(q) || '%'
      )
    )
  order by (p.verification_status = 'approved') desc, p.created_at desc
  limit least(coalesce(lim, 20), 50);
$$;

grant execute on function public.search_profiles(text, int) to authenticated;
