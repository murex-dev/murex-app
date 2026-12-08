-- 03 - events, projects and happenings, published from the admin app
--
-- Muse: this is Abdo's item 3. He does not understand the circles section and
-- asked for it to be replaced by a section of events, projects and happenings
-- that only the admin app can publish. This file is the table behind it.
--
-- Nothing in here has been applied by the app, and the app will not render the
-- section until you apply it: a section with no table behind it is exactly the
-- kind of dead surface he keeps finding.
--
-- "Admin" means public.is_admin(), the same flag every admin-only policy in
-- rls.sql already uses. It is written only by server-side flows, never by the
-- app. Cover images go in the existing `covers` bucket, whose write policy
-- already scopes a file to the uploader's own folder.

begin;

create table if not exists public.events (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null default 'event'
                 check (kind in ('event', 'project', 'happening')),
  title        text not null
                 check (char_length(btrim(title)) between 3 and 120),
  body         text check (body is null or char_length(body) <= 2000),
  cover_path   text,
  starts_at    timestamptz not null,
  ends_at      timestamptz,
  is_online    boolean not null default false,
  location     text check (location is null or char_length(location) <= 120),
  link_url     text check (link_url is null or link_url ~ '^https://'),
  status       text not null default 'draft'
                 check (status in ('draft', 'published', 'archived')),
  published_at timestamptz,
  created_by   uuid references public.profiles(id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  -- a cover belongs to whoever uploaded it, the same rule profiles and
  -- projects use, so one person cannot point a row at another's file
  constraint events_cover_owner check (
    cover_path is null
    or split_part(cover_path, '/', 1) = coalesce(created_by::text, '')
  ),
  -- an end that comes before its start is a typo, not a happening
  constraint events_window check (ends_at is null or ends_at >= starts_at)
);

create index if not exists events_feed_idx
  on public.events (status, starts_at desc) where deleted_at is null;
create index if not exists events_kind_idx
  on public.events (kind, starts_at desc) where deleted_at is null;
create index if not exists events_author_idx on public.events (created_by);

drop trigger if exists set_updated_at on public.events;
create trigger set_updated_at before update on public.events
  for each row execute function public.set_updated_at();

alter table public.events enable row level security;

-- everyone signed in reads what is published; the admin reads the drafts too,
-- which is what the admin app needs to edit something before it goes out
drop policy if exists events_select on public.events;
create policy events_select on public.events
  for select to authenticated
  using (deleted_at is null and (status = 'published' or public.is_admin()));

-- only the admin app writes. Nothing in the user app has a path to this.
drop policy if exists events_admin_write on public.events;
create policy events_admin_write on public.events
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

grant select on public.events to authenticated;
grant insert, update, delete on public.events to authenticated;

commit;
