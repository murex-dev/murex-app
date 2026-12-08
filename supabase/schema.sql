-- ============================================================================
-- MuRex app - schema (Supabase project: murex-app)
-- Target: https://rzxrbzohomnuqztjxagp.supabase.co
-- Spec: SPEC.md sections 23 (tables), 24 (storage), 29 (security), 32 (phases)
-- Apply order: schema.sql -> rls.sql -> storage.sql   (see README.md)
-- No secret keys, no service-role key, no sample rows in this file.
-- ============================================================================
-- Conventions
--   * uuid primary keys (gen_random_uuid, built into PostgreSQL 13+)
--   * created_at / updated_at timestamptz, soft delete via deleted_at where needed
--   * enums are text + CHECK (easier to extend than pg enums)
--   * image_path columns are storage paths shaped "<user_id>/<file>"; the CHECK
--     constraints below force the first path segment to be the owner's id
--   * streaks and achievements are written by server-side functions only
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. profiles  (one row per auth user)
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id               uuid primary key references auth.users(id) on delete cascade,
  username         text not null,
  display_name     text not null,
  bio              text,
  country          text,
  skills           text[] not null default '{}',
  current_learning text,
  github_url       text,
  portfolio_url    text,
  avatar_path      text,
  cover_path       text,
  is_private       boolean not null default false,
  is_admin         boolean not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint profiles_username_format check (username ~ '^[a-z0-9_]{3,30}$'),
  constraint profiles_display_name_len check (char_length(btrim(display_name)) between 1 and 50),
  constraint profiles_bio_len check (bio is null or char_length(bio) <= 300),
  constraint profiles_country_len check (country is null or char_length(country) <= 60),
  constraint profiles_current_learning_len check (current_learning is null or char_length(current_learning) <= 140),
  constraint profiles_skills_len check (cardinality(skills) <= 20),
  constraint profiles_github_url check (github_url is null or github_url ~ '^https://'),
  constraint profiles_portfolio_url check (portfolio_url is null or portfolio_url ~ '^https://'),
  constraint profiles_avatar_path check (avatar_path is null or split_part(avatar_path, '/', 1) = id::text),
  constraint profiles_cover_path check (cover_path is null or split_part(cover_path, '/', 1) = id::text)
);
create unique index if not exists profiles_username_key on public.profiles (lower(username));

-- the part of a profile anyone signed in may see, so a private profile can
-- still be found and followed: name, username, photo and the private flag.
-- Everything else on a private profile stays behind profiles_select.
create or replace view public.profile_cards as
  select p.id, p.username, p.display_name, p.avatar_path, p.is_private
    from public.profiles p;

-- usernames nobody may take: they would look like the team or the app itself
create table if not exists public.reserved_usernames (
  name text primary key
);
insert into public.reserved_usernames (name) values
  ('admin'), ('administrator'), ('root'), ('system'), ('support'), ('help'),
  ('official'), ('murex'), ('murexapp'), ('murex_app'), ('api'), ('security'),
  ('moderator'), ('mod'), ('staff'), ('team'), ('info'), ('contact'),
  ('settings'), ('profile'), ('home'), ('login'), ('signup'), ('me')
on conflict (name) do nothing;

-- when the username was last changed (null until the first change), so a name
-- cannot be cycled to dodge blocks or to impersonate someone
alter table public.profiles
  add column if not exists username_changed_at timestamptz;
create index if not exists profiles_created_idx on public.profiles (created_at desc);

-- ---------------------------------------------------------------------------
-- 2. user_settings  (privacy + notification prefs, enforced in RLS)
-- ---------------------------------------------------------------------------
create table if not exists public.user_settings (
  user_id              uuid primary key references public.profiles(id) on delete cascade,
  who_can_message      text not null default 'everyone' check (who_can_message in ('everyone','followers','nobody')),
  who_can_view_stories text not null default 'followers' check (who_can_view_stories in ('everyone','followers','nobody')),
  notify_follows       boolean not null default true,
  notify_likes         boolean not null default true,
  notify_comments      boolean not null default true,
  notify_replies       boolean not null default true,
  notify_messages      boolean not null default true,
  notify_circles       boolean not null default true,
  notify_achievements  boolean not null default true,
  push_enabled         boolean not null default false,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 3. follows
-- ---------------------------------------------------------------------------
create table if not exists public.follows (
  follower_id  uuid not null references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint follows_no_self check (follower_id <> following_id)
);
create index if not exists follows_following_idx on public.follows (following_id);

-- ---------------------------------------------------------------------------
-- 4. projects
-- ---------------------------------------------------------------------------
create table if not exists public.projects (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null references public.profiles(id) on delete cascade,
  name         text not null check (char_length(btrim(name)) between 1 and 80),
  description  text check (description is null or char_length(description) <= 2000),
  cover_path   text check (cover_path is null or split_part(cover_path, '/', 1) = owner_id::text),
  technologies text[] not null default '{}' check (cardinality(technologies) <= 20),
  project_url  text check (project_url is null or project_url ~ '^https://'),
  github_url   text check (github_url is null or github_url ~ '^https://'),
  status       text not null default 'idea' check (status in ('idea','in_progress','completed','paused')),
  is_public    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz
);
create index if not exists projects_owner_idx on public.projects (owner_id, created_at desc);
create index if not exists projects_status_idx on public.projects (status, created_at desc) where deleted_at is null;
create index if not exists projects_technologies_idx on public.projects using gin (technologies);

-- ---------------------------------------------------------------------------
-- 5. posts
-- ---------------------------------------------------------------------------
create table if not exists public.posts (
  id          uuid primary key default gen_random_uuid(),
  author_id   uuid not null references public.profiles(id) on delete cascade,
  kind        text not null default 'text' check (kind in ('text','image','achievement','project_update','question','poll')),
  body        text check (body is null or char_length(body) <= 5000),
  image_path  text check (image_path is null or split_part(image_path, '/', 1) = author_id::text),
  project_id  uuid references public.projects(id) on delete set null,
  visibility  text not null default 'public' check (visibility in ('public','followers')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz,
  constraint posts_needs_content check (
    (kind = 'image' and image_path is not null)
    or (kind <> 'image' and body is not null and char_length(btrim(body)) > 0)
  ),
  constraint posts_project_update_needs_project check (kind <> 'project_update' or project_id is not null)
);
create index if not exists posts_feed_idx on public.posts (created_at desc) where deleted_at is null;
create index if not exists posts_author_idx on public.posts (author_id, created_at desc) where deleted_at is null;
create index if not exists posts_project_idx on public.posts (project_id) where project_id is not null;

-- 6. post_likes
create table if not exists public.post_likes (
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index if not exists post_likes_user_idx on public.post_likes (user_id, created_at desc);

-- 7. comments  (post comments and project comments, replies via parent_comment_id)
create table if not exists public.comments (
  id                uuid primary key default gen_random_uuid(),
  author_id         uuid not null references public.profiles(id) on delete cascade,
  post_id           uuid references public.posts(id) on delete cascade,
  project_id        uuid references public.projects(id) on delete cascade,
  parent_comment_id uuid references public.comments(id) on delete cascade,
  body              text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  deleted_at        timestamptz,
  constraint comments_one_target check (num_nonnulls(post_id, project_id) = 1)
);
create index if not exists comments_post_idx on public.comments (post_id, created_at) where post_id is not null;
create index if not exists comments_project_idx on public.comments (project_id, created_at) where project_id is not null;
create index if not exists comments_parent_idx on public.comments (parent_comment_id) where parent_comment_id is not null;

-- 8. comment_likes
create table if not exists public.comment_likes (
  comment_id uuid not null references public.comments(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

-- 9. post_poll_options / post_poll_votes  (helper tables for kind = 'poll')
create table if not exists public.post_poll_options (
  id       uuid primary key default gen_random_uuid(),
  post_id  uuid not null references public.posts(id) on delete cascade,
  label    text not null check (char_length(btrim(label)) between 1 and 80),
  sort_order smallint not null check (sort_order between 0 and 9),
  unique (post_id, sort_order),
  unique (post_id, id)
);

create table if not exists public.post_poll_votes (
  post_id    uuid not null,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  option_id  uuid not null,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id),
  foreign key (post_id, option_id) references public.post_poll_options (post_id, id) on delete cascade
);

-- 10. saves  (saved posts and saved projects)
create table if not exists public.saves (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  post_id    uuid references public.posts(id) on delete cascade,
  project_id uuid references public.projects(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint saves_one_target check (num_nonnulls(post_id, project_id) = 1)
);
create unique index if not exists saves_user_post_key on public.saves (user_id, post_id) where post_id is not null;
create unique index if not exists saves_user_project_key on public.saves (user_id, project_id) where project_id is not null;

-- 11. stories  (24h TTL, no video in v1)
create table if not exists public.stories (
  id               uuid primary key default gen_random_uuid(),
  author_id        uuid not null references public.profiles(id) on delete cascade,
  title            text check (title is null or char_length(title) <= 60),
  body             text check (body is null or char_length(body) <= 300),
  image_path       text check (image_path is null or split_part(image_path, '/', 1) = author_id::text),
  background_color text check (background_color is null or background_color ~ '^#[0-9A-Fa-f]{6}$'),
  project_id       uuid references public.projects(id) on delete set null,
  created_at       timestamptz not null default now(),
  expires_at       timestamptz not null default now() + interval '24 hours',
  deleted_at       timestamptz,
  constraint stories_has_content check (image_path is not null or (body is not null and char_length(btrim(body)) > 0)),
  constraint stories_ttl check (expires_at <= created_at + interval '24 hours')
);
create index if not exists stories_author_idx on public.stories (author_id, created_at desc) where deleted_at is null;
create index if not exists stories_expiry_idx on public.stories (expires_at) where deleted_at is null;

-- 12. story_views
create table if not exists public.story_views (
  story_id  uuid not null references public.stories(id) on delete cascade,
  viewer_id uuid not null references public.profiles(id) on delete cascade,
  viewed_at timestamptz not null default now(),
  primary key (story_id, viewer_id)
);

-- 13. circles
create table if not exists public.circles (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null references public.profiles(id) on delete cascade,
  name        text not null check (char_length(btrim(name)) between 2 and 60),
  description text check (description is null or char_length(description) <= 300),
  avatar_path text check (avatar_path is null or split_part(avatar_path, '/', 1) = owner_id::text),
  is_private  boolean not null default false,
  max_members smallint not null default 10 check (max_members between 2 and 10),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create unique index if not exists circles_name_key on public.circles (lower(name)) where deleted_at is null;

-- 14. circle_members
create table if not exists public.circle_members (
  circle_id uuid not null references public.circles(id) on delete cascade,
  user_id   uuid not null references public.profiles(id) on delete cascade,
  role      text not null default 'member' check (role in ('owner','moderator','member')),
  joined_at timestamptz not null default now(),
  primary key (circle_id, user_id)
);
create index if not exists circle_members_user_idx on public.circle_members (user_id);

-- 15. circle_posts
create table if not exists public.circle_posts (
  id         uuid primary key default gen_random_uuid(),
  circle_id  uuid not null references public.circles(id) on delete cascade,
  author_id  uuid not null references public.profiles(id) on delete cascade,
  body       text not null check (char_length(btrim(body)) between 1 and 5000),
  image_path text check (image_path is null or split_part(image_path, '/', 1) = author_id::text),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index if not exists circle_posts_circle_idx on public.circle_posts (circle_id, created_at desc) where deleted_at is null;

-- 16. daily_pulses / 17. options / 18. votes
create table if not exists public.daily_pulses (
  id         uuid primary key default gen_random_uuid(),
  question   text not null check (char_length(btrim(question)) between 5 and 200),
  pulse_date date not null unique,
  is_active  boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.daily_pulse_options (
  id       uuid primary key default gen_random_uuid(),
  pulse_id uuid not null references public.daily_pulses(id) on delete cascade,
  label    text not null check (char_length(btrim(label)) between 1 and 80),
  sort_order smallint not null check (sort_order between 0 and 9),
  unique (pulse_id, sort_order),
  unique (pulse_id, id)
);

create table if not exists public.daily_pulse_votes (
  pulse_id   uuid not null,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  option_id  uuid not null,
  created_at timestamptz not null default now(),
  primary key (pulse_id, user_id),
  foreign key (pulse_id, option_id) references public.daily_pulse_options (pulse_id, id) on delete cascade
);

-- 19. streaks  (server-written only)
create table if not exists public.streaks (
  user_id            uuid primary key references public.profiles(id) on delete cascade,
  current_streak     integer not null default 0 check (current_streak >= 0),
  best_streak        integer not null default 0 check (best_streak >= 0),
  last_activity_date date,
  timezone           text not null default 'UTC',
  updated_at         timestamptz not null default now(),
  constraint streaks_best_gte_current check (best_streak >= current_streak)
);

-- 20. streak_activities  (append-only log of qualifying activity)
create table if not exists public.streak_activities (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  activity_date date not null,
  kind          text not null check (kind in ('post','circle_post','timeline_event','challenge','achievement','comment')),
  source_id     uuid,
  created_at    timestamptz not null default now(),
  unique (user_id, kind, source_id)
);
create index if not exists streak_activities_user_idx on public.streak_activities (user_id, activity_date desc);

-- 21. timeline_events
create table if not exists public.timeline_events (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  kind        text not null default 'custom' check (kind in
                ('first_line_of_code','first_project','first_published_project','first_team',
                 'first_challenge','new_skill','project_completed','learning_milestone','custom')),
  title       text not null check (char_length(btrim(title)) between 1 and 120),
  description text check (description is null or char_length(description) <= 1000),
  event_date  date not null,
  image_path  text check (image_path is null or split_part(image_path, '/', 1) = user_id::text),
  project_id  uuid references public.projects(id) on delete set null,
  is_public   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists timeline_events_user_idx on public.timeline_events (user_id, event_date desc) where deleted_at is null;

-- 22. project_likes
create table if not exists public.project_likes (
  project_id uuid not null references public.projects(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (project_id, user_id)
);

-- 23. challenges / 24. challenge_participants
create table if not exists public.challenges (
  id            uuid primary key default gen_random_uuid(),
  title         text not null check (char_length(btrim(title)) between 1 and 120),
  description   text check (description is null or char_length(description) <= 1000),
  requirements  text check (requirements is null or char_length(requirements) <= 1000),
  duration_days integer not null default 7 check (duration_days between 1 and 365),
  is_active     boolean not null default true,
  created_by    uuid references public.profiles(id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table if not exists public.challenge_participants (
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  status       text not null default 'joined' check (status in ('joined','in_progress','completed','abandoned')),
  progress     smallint not null default 0 check (progress between 0 and 100),
  joined_at    timestamptz not null default now(),
  completed_at timestamptz,
  primary key (challenge_id, user_id),
  constraint challenge_completed_has_date check ((status = 'completed') = (completed_at is not null))
);
create index if not exists challenge_participants_user_idx on public.challenge_participants (user_id);

-- 25. achievements / 26. user_achievements  (server-awarded only)
create table if not exists public.achievements (
  id          uuid primary key default gen_random_uuid(),
  code        text not null unique check (code ~ '^[a-z0-9_]{3,40}$'),
  title       text not null check (char_length(btrim(title)) between 1 and 80),
  description text check (description is null or char_length(description) <= 300),
  icon_path   text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.user_achievements (
  user_id        uuid not null references public.profiles(id) on delete cascade,
  achievement_id uuid not null references public.achievements(id) on delete cascade,
  awarded_at     timestamptz not null default now(),
  primary key (user_id, achievement_id)
);

-- 27. conversations / 28. conversation_members / 29. messages
create table if not exists public.conversations (
  id              uuid primary key default gen_random_uuid(),
  created_by      uuid references public.profiles(id) on delete set null,
  is_group        boolean not null default false,
  last_message_at timestamptz,
  created_at      timestamptz not null default now()
);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id         uuid not null references public.profiles(id) on delete cascade,
  joined_at       timestamptz not null default now(),
  last_read_at    timestamptz,
  is_muted        boolean not null default false,
  deleted_at      timestamptz,
  primary key (conversation_id, user_id)
);
create index if not exists conversation_members_user_idx on public.conversation_members (user_id);

create table if not exists public.messages (
  id                uuid primary key default gen_random_uuid(),
  conversation_id   uuid not null references public.conversations(id) on delete cascade,
  sender_id         uuid not null references public.profiles(id) on delete cascade,
  body              text check (body is null or char_length(body) <= 4000),
  image_path        text check (image_path is null or split_part(image_path, '/', 1) = sender_id::text),
  audio_path        text check (audio_path is null or split_part(audio_path, '/', 1) = sender_id::text),
  audio_duration_ms integer check (audio_duration_ms is null or audio_duration_ms between 0 and 600000),
  reply_to_id       uuid references public.messages(id) on delete set null,
  created_at        timestamptz not null default now(),
  edited_at         timestamptz,
  deleted_at        timestamptz,
  constraint messages_has_content check (
    image_path is not null
    or audio_path is not null
    or (body is not null and char_length(btrim(body)) > 0)
  )
);
create index if not exists messages_conversation_idx on public.messages (conversation_id, created_at desc);

-- v10 chat: replies and voice notes on an existing database
alter table public.messages add column if not exists audio_path text;
alter table public.messages add column if not exists audio_duration_ms integer;
alter table public.messages add column if not exists reply_to_id uuid references public.messages(id) on delete set null;
alter table public.messages drop constraint if exists messages_has_content;
alter table public.messages add constraint messages_has_content check (
  image_path is not null
  or audio_path is not null
  or (body is not null and char_length(btrim(body)) > 0)
);
alter table public.messages drop constraint if exists messages_audio_owner;
alter table public.messages add constraint messages_audio_owner
  check (audio_path is null or split_part(audio_path, '/', 1) = sender_id::text);

-- 29b. message_reactions  (one reaction per person per message)
create table if not exists public.message_reactions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  reaction   text not null check (reaction in ('like','love','laugh','wow','sad','angry')),
  created_at timestamptz not null default now(),
  primary key (message_id, user_id)
);
create index if not exists message_reactions_message_idx on public.message_reactions (message_id);

-- 30. notifications  (written by triggers/functions only)
create table if not exists public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  actor_id    uuid references public.profiles(id) on delete cascade,
  kind        text not null check (kind in
                ('new_follower','new_like','new_comment','new_reply','circle_invitation',
                 'circle_activity','new_message','story_interaction','achievement','system')),
  entity_type text check (entity_type is null or entity_type in ('post','comment','story','project','circle','conversation','challenge')),
  entity_id   uuid,
  is_read     boolean not null default false,
  created_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc) where deleted_at is null;
create unique index if not exists notifications_dedupe_key
  on public.notifications (user_id, kind, actor_id, entity_id)
  where deleted_at is null;

-- 31. reports
create table if not exists public.reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('user','post','comment','story','message','circle')),
  target_id   uuid not null,
  reason      text not null check (reason in ('spam','harassment','inappropriate','fake_account','other')),
  details     text check (details is null or char_length(details) <= 1000),
  status      text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  created_at  timestamptz not null default now(),
  resolved_at timestamptz,
  resolved_by uuid references public.profiles(id) on delete set null,
  unique (reporter_id, target_type, target_id)
);
create index if not exists reports_status_idx on public.reports (status, created_at desc);

-- 32. blocks
create table if not exists public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint blocks_no_self check (blocker_id <> blocked_id)
);
create index if not exists blocks_blocked_idx on public.blocks (blocked_id);

-- 33. rate_limit_events  (helper: server-side rate limiting, no client access)
create table if not exists public.rate_limit_events (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  action     text not null check (action in ('post','comment','message','follow','report','story','circle_post','pulse_vote')),
  created_at timestamptz not null default now()
);
create index if not exists rate_limit_events_lookup_idx on public.rate_limit_events (user_id, action, created_at desc);

-- ============================================================================
-- PART 2 - helper functions
-- All SECURITY DEFINER functions pin search_path and are owned by the table
-- owner, so RLS policies can use them without recursing into their own tables.
-- None of them trusts the client: every one reads the caller from auth.uid().
-- ============================================================================

-- keep updated_at fresh ------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- who is calling -------------------------------------------------------------
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((select p.is_admin from public.profiles p where p.id = auth.uid()), false);
$$;

create or replace function public.is_blocked_between(a uuid, b uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.blocks bl
     where (bl.blocker_id = a and bl.blocked_id = b)
        or (bl.blocker_id = b and bl.blocked_id = a)
  );
$$;

create or replace function public.is_following(follower uuid, author uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.follows f where f.follower_id = follower and f.following_id = author);
$$;

-- private profile: owner and followers see it, others only basic info --------
create or replace function public.can_view_profile(p_profile uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select case
    when p_profile is null or auth.uid() is null then false
    when p_profile = auth.uid() then true
    when public.is_blocked_between(auth.uid(), p_profile) then false
    else coalesce((select not p.is_private from public.profiles p where p.id = p_profile), false)
      or public.is_following(auth.uid(), p_profile)
  end;
$$;

-- can the current user see this post at all? one copy of the visibility rule,
-- so comments, likes and poll options can never leak a post that posts_select
-- would hide (private author, non-follower, or soft-deleted post).
create or replace function public.can_view_post(p_post uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from public.posts p
     where p.id = p_post
       and (
         p.author_id = auth.uid()
         or (
           p.deleted_at is null
           and public.can_view_profile(p.author_id)
           and (p.visibility = 'public' or public.is_following(auth.uid(), p.author_id))
         )
       )
  );
$$;

-- same idea for projects: the owner, or a public project whose owner is visible.
create or replace function public.can_view_project(p_project uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from public.projects p
     where p.id = p_project
       and (
         p.owner_id = auth.uid()
         or (p.deleted_at is null and p.is_public and public.can_view_profile(p.owner_id))
       )
  );
$$;

-- stories respect who_can_view_stories, blocks, 24h TTL and soft delete ------
-- story_visible_to() reads settings/follows only, never the stories table, so a
-- policy can call it on a row that is being inserted (INSERT ... RETURNING).
create or replace function public.story_visible_to(p_author uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select case
    when p_author is null or auth.uid() is null then false
    when p_author = auth.uid() then true
    when public.is_blocked_between(auth.uid(), p_author) then false
    when not public.can_view_profile(p_author) then false
    else coalesce((
      select case us.who_can_view_stories
               when 'everyone' then true
               when 'followers' then public.is_following(auth.uid(), p_author)
               else false
             end
      from public.user_settings us where us.user_id = p_author
    ), public.is_following(auth.uid(), p_author))
  end;
$$;

create or replace function public.can_view_story(p_story uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((
    select s.deleted_at is null
           and s.expires_at > now()
           and public.story_visible_to(s.author_id)
      from public.stories s where s.id = p_story
  ), false);
$$;

create or replace function public.is_circle_member(p_circle uuid, p_user uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.circle_members m where m.circle_id = p_circle and m.user_id = p_user);
$$;

create or replace function public.circle_role(p_circle uuid, p_user uuid)
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select m.role from public.circle_members m where m.circle_id = p_circle and m.user_id = p_user;
$$;

create or replace function public.is_conversation_member(p_conv uuid, p_user uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.conversation_members m
     where m.conversation_id = p_conv and m.user_id = p_user and m.deleted_at is null
  );
$$;

-- may p_from open a conversation with p_to? (settings + blocks) --------------
create or replace function public.can_message(p_from uuid, p_to uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select case
    when p_from is null or p_to is null or p_from = p_to then false
    when public.is_blocked_between(p_from, p_to) then false
    else coalesce((
      select case us.who_can_message
               when 'everyone' then true
               when 'followers' then public.is_following(p_from, p_to)
               else false
             end
      from public.user_settings us where us.user_id = p_to
    ), public.is_following(p_from, p_to))
  end;
$$;

-- does the recipient want this kind of notification? -------------------------
create or replace function public.wants_notification(p_user uuid, p_kind text)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((
    select case p_kind
             when 'new_follower'      then us.notify_follows
             when 'new_like'          then us.notify_likes
             when 'new_comment'       then us.notify_comments
             when 'new_reply'         then us.notify_replies
             when 'new_message'       then us.notify_messages
             when 'circle_invitation' then us.notify_circles
             when 'circle_activity'   then us.notify_circles
             when 'achievement'       then us.notify_achievements
             else true
           end
    from public.user_settings us where us.user_id = p_user
  ), true);
$$;

-- server-side rate limiting (SPEC 29) ----------------------------------------
create or replace function public.enforce_rate_limit()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_action text    := tg_argv[0];
  v_max    integer := tg_argv[1]::integer;
  v_window interval := tg_argv[2]::interval;
  v_user   uuid;
  v_count  integer;
begin
  v_user := coalesce(
    (to_jsonb(new) ->> 'user_id')::uuid,
    (to_jsonb(new) ->> 'author_id')::uuid,
    (to_jsonb(new) ->> 'sender_id')::uuid,
    (to_jsonb(new) ->> 'reporter_id')::uuid,
    (to_jsonb(new) ->> 'follower_id')::uuid,
    (to_jsonb(new) ->> 'viewer_id')::uuid,
    auth.uid()
  );
  if v_user is null then
    raise exception 'rate_limit_unknown_user' using errcode = 'P0001';
  end if;
  select count(*) into v_count
    from public.rate_limit_events e
   where e.user_id = v_user and e.action = v_action and e.created_at > now() - v_window;
  if v_count >= v_max then
    raise exception 'rate_limit_exceeded: too many % actions, try again later', v_action using errcode = 'P0001';
  end if;
  insert into public.rate_limit_events (user_id, action) values (v_user, v_action);
  return new;
end $$;

-- streaks: server side, timezone aware, one increment per local day ----------
create or replace function public.record_streak_activity(p_user uuid, p_kind text, p_source uuid default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_tz    text;
  v_today date;
  v_last  date;
  v_cur   integer;
begin
  if p_user is null then return; end if;
  select coalesce(s.timezone, 'UTC') into v_tz from public.streaks s where s.user_id = p_user;
  v_tz := coalesce(v_tz, 'UTC');
  v_today := (now() at time zone v_tz)::date;

  insert into public.streak_activities (user_id, activity_date, kind, source_id)
  values (p_user, v_today, p_kind, p_source)
  on conflict do nothing;
  if not found then
    return; -- duplicate activity, nothing to count
  end if;

  insert into public.streaks (user_id, timezone) values (p_user, v_tz)
  on conflict (user_id) do nothing;

  select last_activity_date, current_streak into v_last, v_cur
    from public.streaks where user_id = p_user for update;

  if v_last = v_today then
    return; -- already counted today
  elsif v_last = v_today - 1 then
    update public.streaks
       set current_streak = current_streak + 1,
           best_streak    = greatest(best_streak, current_streak + 1),
           last_activity_date = v_today,
           updated_at = now()
     where user_id = p_user;
  else
    update public.streaks
       set current_streak = 1,
           best_streak    = greatest(best_streak, 1),
           last_activity_date = v_today,
           updated_at = now()
     where user_id = p_user;
  end if;

  if (select current_streak from public.streaks where user_id = p_user) >= 7 then
    perform public.award_achievement(p_user, 'streak_7');
  end if;
end $$;

-- achievements: only this function writes user_achievements ------------------
create or replace function public.award_achievement(p_user uuid, p_code text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_achievement uuid;
begin
  if p_user is null then return; end if;
  select id into v_achievement from public.achievements where code = p_code;
  if v_achievement is null then
    return; -- definitions are created by the admin panel; nothing to award yet
  end if;
  insert into public.user_achievements (user_id, achievement_id)
  values (p_user, v_achievement)
  on conflict do nothing;
  if found then
    insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
    values (p_user, null, 'achievement', null, v_achievement)
    on conflict do nothing;
  end if;
end $$;

-- timezone for the streak day boundary (client sets it, value is validated) --
create or replace function public.set_my_timezone(p_tz text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = 'P0001'; end if;
  if p_tz is null or not exists (select 1 from pg_timezone_names where name = p_tz) then
    raise exception 'invalid_timezone' using errcode = 'P0001';
  end if;
  insert into public.streaks (user_id, timezone) values (auth.uid(), p_tz)
  on conflict (user_id) do update set timezone = excluded.timezone, updated_at = now();
end $$;

-- ============================================================================
-- PART 3 - triggers: notifications, counters, streaks, achievements
-- Notifications are written here, never by the client.
-- ============================================================================

-- new follower ---------------------------------------------------------------
create or replace function public.trg_notify_follow()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if public.wants_notification(new.following_id, 'new_follower')
     and not public.is_blocked_between(new.follower_id, new.following_id) then
    insert into public.notifications (user_id, actor_id, kind)
    values (new.following_id, new.follower_id, 'new_follower')
    on conflict do nothing;
  end if;
  return new;
end $$;

-- new like on a post ---------------------------------------------------------
create or replace function public.trg_notify_post_like()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_author uuid;
begin
  select author_id into v_author from public.posts where id = new.post_id;
  if v_author is not null and v_author <> new.user_id
     and public.wants_notification(v_author, 'new_like')
     and not public.is_blocked_between(new.user_id, v_author) then
    insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
    values (v_author, new.user_id, 'new_like', 'post', new.post_id)
    on conflict do nothing;
  end if;
  return new;
end $$;

-- new comment / reply --------------------------------------------------------
create or replace function public.trg_notify_comment()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_owner uuid;
  v_kind  text := 'new_comment';
begin
  if new.parent_comment_id is not null then
    select author_id into v_owner from public.comments where id = new.parent_comment_id;
    v_kind := 'new_reply';
  elsif new.post_id is not null then
    select author_id into v_owner from public.posts where id = new.post_id;
  else
    select owner_id into v_owner from public.projects where id = new.project_id;
  end if;
  if v_owner is not null and v_owner <> new.author_id
     and public.wants_notification(v_owner, v_kind)
     and not public.is_blocked_between(new.author_id, v_owner) then
    insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
    values (v_owner, new.author_id, v_kind, 'comment', new.id)
    on conflict do nothing;
  end if;
  return new;
end $$;

-- new message: bump the conversation, notify the other members ---------------
create or replace function public.trg_after_message()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  update public.conversations set last_message_at = new.created_at where id = new.conversation_id;
  insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
  select m.user_id, new.sender_id, 'new_message', 'conversation', new.conversation_id
    from public.conversation_members m
   where m.conversation_id = new.conversation_id
     and m.user_id <> new.sender_id
     and m.deleted_at is null
     and public.wants_notification(m.user_id, 'new_message')
     and not public.is_blocked_between(new.sender_id, m.user_id)
  on conflict (user_id, kind, actor_id, entity_id) where deleted_at is null
  do update set created_at = now(), is_read = false;
  return new;
end $$;

-- someone joined a circle -> tell the owner ---------------------------------
create or replace function public.trg_notify_circle_join()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_owner uuid;
begin
  select owner_id into v_owner from public.circles where id = new.circle_id;
  if v_owner is not null and v_owner <> new.user_id
     and public.wants_notification(v_owner, 'circle_activity')
     and not public.is_blocked_between(new.user_id, v_owner) then
    insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
    values (v_owner, new.user_id, 'circle_activity', 'circle', new.circle_id)
    on conflict do nothing;
  end if;
  return new;
end $$;

-- circle capacity + owner membership ---------------------------------------
create or replace function public.enforce_circle_capacity()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_max smallint; v_count integer;
begin
  select max_members into v_max from public.circles where id = new.circle_id;
  select count(*) into v_count from public.circle_members where circle_id = new.circle_id;
  if v_count >= coalesce(v_max, 10) then
    raise exception 'circle_full: this circle has reached its member limit' using errcode = 'P0001';
  end if;
  return new;
end $$;

create or replace function public.trg_circle_owner_membership()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into public.circle_members (circle_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict do nothing;
  return new;
end $$;

create or replace function public.prevent_circle_owner_leave()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_owner uuid;
begin
  select owner_id into v_owner from public.circles where id = old.circle_id;
  if v_owner = old.user_id then
    raise exception 'owner_cannot_leave: transfer ownership or delete the circle first' using errcode = 'P0001';
  end if;
  return old;
end $$;

-- replies must stay on the same post/project -------------------------------
create or replace function public.check_comment_target()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_parent public.comments;
begin
  if new.parent_comment_id is not null then
    select * into v_parent from public.comments where id = new.parent_comment_id;
    if v_parent.id is null then
      raise exception 'parent_comment_not_found' using errcode = 'P0001';
    end if;
    if v_parent.post_id is distinct from new.post_id
       or v_parent.project_id is distinct from new.project_id then
      raise exception 'reply_target_mismatch: a reply must belong to the same post or project' using errcode = 'P0001';
    end if;
  end if;
  return new;
end $$;

-- streak + achievement triggers --------------------------------------------
create or replace function public.trg_post_created()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_total integer;
begin
  perform public.record_streak_activity(new.author_id, 'post', new.id);
  select count(*) into v_total from public.posts where author_id = new.author_id and deleted_at is null;
  if v_total = 1 then
    perform public.award_achievement(new.author_id, 'first_post');
  end if;
  return new;
end $$;

create or replace function public.trg_circle_post_created()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.record_streak_activity(new.author_id, 'circle_post', new.id);
  return new;
end $$;

create or replace function public.trg_timeline_event_created()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.record_streak_activity(new.user_id, 'timeline_event', new.id);
  return new;
end $$;

create or replace function public.trg_challenge_joined()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.record_streak_activity(new.user_id, 'challenge', new.challenge_id);
  return new;
end $$;

create or replace function public.trg_project_created()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_total integer;
begin
  select count(*) into v_total from public.projects where owner_id = new.owner_id and deleted_at is null;
  if v_total = 1 then
    perform public.award_achievement(new.owner_id, 'first_project');
  end if;
  return new;
end $$;

create or replace function public.trg_project_status()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status = 'completed' and old.status is distinct from 'completed' then
    perform public.award_achievement(new.owner_id, 'project_completed');
  end if;
  return new;
end $$;

create or replace function public.trg_circle_member_created()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_total integer;
begin
  select count(*) into v_total from public.circle_members where user_id = new.user_id;
  if v_total = 1 then
    perform public.award_achievement(new.user_id, 'first_circle');
  end if;
  return new;
end $$;

-- ============================================================================
-- PART 4 - RPCs the Flutter app calls
-- ============================================================================

-- create (or reopen) a one-to-one conversation; blocks and settings enforced -
create or replace function public.create_direct_conversation(p_other uuid)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_me   uuid := auth.uid();
  v_conv uuid;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = 'P0001'; end if;
  if p_other is null or p_other = v_me then
    raise exception 'invalid_recipient' using errcode = 'P0001';
  end if;
  if not public.can_message(v_me, p_other) then
    raise exception 'not_allowed_to_message' using errcode = 'P0001';
  end if;

  select c.id into v_conv
    from public.conversations c
    join public.conversation_members m1 on m1.conversation_id = c.id and m1.user_id = v_me
    join public.conversation_members m2 on m2.conversation_id = c.id and m2.user_id = p_other
   where c.is_group = false
   limit 1;

  if v_conv is not null then
    -- reopening a chat has to bring it back for both sides, not just the caller
    update public.conversation_members
       set deleted_at = null
     where conversation_id = v_conv and user_id in (v_me, p_other);
    return v_conv;
  end if;

  insert into public.conversations (created_by) values (v_me) returning id into v_conv;
  insert into public.conversation_members (conversation_id, user_id)
  values (v_conv, v_me), (v_conv, p_other);
  return v_conv;
end $$;

-- invite someone to a circle (private circles require this before joining) ---
create or replace function public.invite_to_circle(p_circle uuid, p_user uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = 'P0001'; end if;
  if not public.is_circle_member(p_circle, auth.uid()) then
    raise exception 'not_a_member' using errcode = 'P0001';
  end if;
  if public.is_circle_member(p_circle, p_user) then
    raise exception 'already_member' using errcode = 'P0001';
  end if;
  if public.is_blocked_between(auth.uid(), p_user) then
    raise exception 'blocked' using errcode = 'P0001';
  end if;
  insert into public.notifications (user_id, actor_id, kind, entity_type, entity_id)
  values (p_user, auth.uid(), 'circle_invitation', 'circle', p_circle)
  on conflict do nothing;
end $$;

-- finish a challenge (server decides completion, then awards the badge) ------
create or replace function public.complete_challenge(p_challenge uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = 'P0001'; end if;
  update public.challenge_participants
     set status = 'completed', progress = 100, completed_at = now()
   where challenge_id = p_challenge and user_id = auth.uid() and status <> 'completed';
  if found then
    perform public.award_achievement(auth.uid(), 'challenge_completed');
  end if;
end $$;

-- vote results without exposing who voted -----------------------------------
create or replace function public.pulse_results(p_pulse uuid)
returns table (option_id uuid, label text, sort_order smallint, votes bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  select o.id, o.label, o.sort_order, count(v.user_id)
    from public.daily_pulse_options o
    left join public.daily_pulse_votes v on v.option_id = o.id
   where o.pulse_id = p_pulse
   group by o.id, o.label, o.sort_order
   order by o.sort_order;
$$;

create or replace function public.post_poll_results(p_post uuid)
returns table (option_id uuid, label text, sort_order smallint, votes bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  select o.id, o.label, o.sort_order, count(v.user_id)
    from public.post_poll_options o
    left join public.post_poll_votes v on v.option_id = o.id
   where o.post_id = p_post
     -- a poll on a post the caller cannot see must not leak its options or
     -- vote counts
     and public.can_view_post(p_post)
   group by o.id, o.label, o.sort_order
   order by o.sort_order;
$$;

-- account deletion: removes the profile and everything cascading from it ----
-- the auth.users row itself is removed by the server-side admin flow, because
-- that needs the service-role key which never ships inside the app (SPEC 29).
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated' using errcode = 'P0001'; end if;
  delete from public.profiles where id = auth.uid();
end $$;

-- usernames: lowercase only, reserved names refused, and a name can be
-- changed once every 30 days (the first change is free, so a user can replace
-- the name generated from their email when they complete the profile)
create or replace function public.check_username()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  new.username := lower(btrim(new.username));
  if exists (select 1 from public.reserved_usernames r where r.name = new.username) then
    raise exception 'username_reserved: this username is not available' using errcode = 'P0001';
  end if;
  if tg_op = 'UPDATE' and new.username is distinct from old.username then
    if old.username_changed_at is not null
       and now() - old.username_changed_at < interval '30 days' then
      raise exception 'username_change_too_soon: a username can be changed once every 30 days'
        using errcode = 'P0001';
    end if;
    new.username_changed_at := now();
  end if;
  return new;
end $$;

drop trigger if exists profiles_check_username on public.profiles;
create trigger profiles_check_username
  before insert or update on public.profiles
  for each row execute function public.check_username();

-- new auth user -> profile + settings + streak row --------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_username text := lower(coalesce(new.raw_user_meta_data ->> 'username', ''));
  v_display  text;
  v_base     text;
  v_n        int := 0;
begin
  -- A username typed by the user is validated; a provider (Google) sends none,
  -- so one is derived from the email instead of failing the sign-up.
  if v_username <> '' and v_username !~ '^[a-z0-9_]{3,30}$' then
    raise exception 'invalid_username: use 3-30 characters, lowercase letters, numbers or underscore'
      using errcode = 'P0001';
  end if;

  -- Google sends full_name/name and no display_name; using them keeps the
  -- person's real name instead of showing their generated username
  v_display := coalesce(
    nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''),
    nullif(btrim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(btrim(new.raw_user_meta_data ->> 'name'), ''),
    v_username);

  if v_username = '' then
    v_base := lower(split_part(coalesce(new.email, ''), '@', 1));
    v_base := regexp_replace(v_base, '[^a-z0-9_]+', '_', 'g');
    v_base := btrim(v_base, '_');
    if char_length(v_base) < 3 then
      v_base := 'user_' || substr(replace(new.id::text, '-', ''), 1, 8);
    end if;
    v_base := left(v_base, 24);
    v_username := v_base;
    loop
      exit when not exists (select 1 from public.profiles p where p.username = v_username)
                and not exists (select 1 from public.reserved_usernames r where r.name = v_username);
      v_n := v_n + 1;
      exit when v_n > 50;
      v_username := left(v_base, 24) || '_' || v_n::text;
    end loop;
    if v_n > 50 then
      v_username := left(v_base, 16) || '_' || substr(md5(random()::text), 1, 8);
    end if;
  end if;

  if v_display = '' then v_display := v_username; end if;

  begin
    insert into public.profiles (id, username, display_name) values (new.id, v_username, v_display);
  exception when unique_violation then
    -- only a name the user picked can be "taken"; a generated one just retries
    if coalesce(new.raw_user_meta_data ->> 'username', '') <> '' then
      raise exception 'username_taken: this username is already in use' using errcode = 'P0001';
    end if;
    v_username := left(v_base, 16) || '_' || substr(md5(random()::text), 1, 8);
    insert into public.profiles (id, username, display_name) values (new.id, v_username, v_display);
  end;

  insert into public.user_settings (user_id) values (new.id) on conflict do nothing;
  insert into public.streaks (user_id, timezone)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'timezone', ''), 'UTC'))
  on conflict do nothing;
  return new;
end $$;

-- ============================================================================
-- PART 5 - attach triggers
-- ============================================================================

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- updated_at
do $$
declare t text;
begin
  foreach t in array array['profiles','user_settings','projects','posts','comments','circles','circle_posts','timeline_events','challenges','achievements']
  loop
    execute format('drop trigger if exists set_updated_at on public.%I', t);
    execute format('create trigger set_updated_at before update on public.%I for each row execute function public.set_updated_at()', t);
  end loop;
end $$;

-- rate limits (per user, per action)
do $$
declare
  v_table  text;
  v_action text;
  v_max    text;
  v_window text;
begin
  for v_table, v_action, v_max, v_window in
    select * from (values
      ('posts','post','10','1 hour'),
      ('comments','comment','60','1 hour'),
      ('messages','message','120','1 hour'),
      ('follows','follow','60','1 hour'),
      ('reports','report','20','1 hour'),
      ('stories','story','20','1 hour'),
      ('circle_posts','circle_post','60','1 hour'),
      ('daily_pulse_votes','pulse_vote','10','1 hour')
    ) as v(tbl, act, mx, win)
  loop
    execute format('drop trigger if exists enforce_rate_limit on public.%I', v_table);
    execute format(
      'create trigger enforce_rate_limit before insert on public.%I for each row execute function public.enforce_rate_limit(%L, %L, %L)',
      v_table, v_action, v_max, v_window);
  end loop;
end $$;

drop trigger if exists notify_follow on public.follows;
create trigger notify_follow after insert on public.follows
  for each row execute function public.trg_notify_follow();

drop trigger if exists notify_post_like on public.post_likes;
create trigger notify_post_like after insert on public.post_likes
  for each row execute function public.trg_notify_post_like();

drop trigger if exists notify_comment on public.comments;
create trigger notify_comment after insert on public.comments
  for each row execute function public.trg_notify_comment();

drop trigger if exists check_comment_target on public.comments;
create trigger check_comment_target before insert on public.comments
  for each row execute function public.check_comment_target();

drop trigger if exists after_message on public.messages;
create trigger after_message after insert on public.messages
  for each row execute function public.trg_after_message();

drop trigger if exists notify_circle_join on public.circle_members;
create trigger notify_circle_join after insert on public.circle_members
  for each row execute function public.trg_notify_circle_join();

drop trigger if exists circle_capacity on public.circle_members;
create trigger circle_capacity before insert on public.circle_members
  for each row execute function public.enforce_circle_capacity();

drop trigger if exists circle_owner_membership on public.circles;
create trigger circle_owner_membership after insert on public.circles
  for each row execute function public.trg_circle_owner_membership();

drop trigger if exists prevent_owner_leave on public.circle_members;
create trigger prevent_owner_leave before delete on public.circle_members
  for each row execute function public.prevent_circle_owner_leave();

drop trigger if exists post_created on public.posts;
create trigger post_created after insert on public.posts
  for each row execute function public.trg_post_created();

drop trigger if exists circle_post_created on public.circle_posts;
create trigger circle_post_created after insert on public.circle_posts
  for each row execute function public.trg_circle_post_created();

drop trigger if exists timeline_event_created on public.timeline_events;
create trigger timeline_event_created after insert on public.timeline_events
  for each row execute function public.trg_timeline_event_created();

drop trigger if exists challenge_joined on public.challenge_participants;
create trigger challenge_joined after insert on public.challenge_participants
  for each row execute function public.trg_challenge_joined();

drop trigger if exists project_created on public.projects;
create trigger project_created after insert on public.projects
  for each row execute function public.trg_project_created();

drop trigger if exists project_status on public.projects;
create trigger project_status after update of status on public.projects
  for each row execute function public.trg_project_status();

drop trigger if exists circle_member_created on public.circle_members;
create trigger circle_member_created after insert on public.circle_members
  for each row execute function public.trg_circle_member_created();
