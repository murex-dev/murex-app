-- ============================================================================
-- MuRex app - Row Level Security, grants and policies
-- Run after schema.sql. Spec: SPEC.md section 29 (security), 23 (RLS rules)
--
-- Rules applied here:
--   * RLS is ON for every table. No policy = no access (default deny).
--   * anon (not signed in) gets nothing: every table needs a real account.
--   * Explicit policy per operation. There is no "allow all" policy anywhere.
--   * Privacy settings (private profile, who can message, who can see stories,
--     blocks) are enforced here, in the database, not in the Flutter UI.
--   * streaks, achievements, notifications, rate limits and conversation
--     creation are written only by SECURITY DEFINER functions and triggers,
--     so the client has no write path to them.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 0. Grants (second layer behind RLS)
-- ---------------------------------------------------------------------------
grant usage on schema public to authenticated;

-- Supabase's default privileges hand anon/authenticated full access on new
-- tables, so start from zero and grant back only what the app needs.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- full CRUD on the tables a signed-in user writes directly
grant select, insert, update, delete on
  public.projects, public.posts, public.comments, public.stories,
  public.circles, public.circle_members, public.circle_posts,
  public.timeline_events, public.blocks
  to authenticated;

-- messages: the sender may edit or soft-delete their own message only
grant select, insert, delete on public.messages to authenticated;
grant update (body, edited_at, deleted_at) on public.messages to authenticated;
-- v10 chat: reactions are the reader's own rows, nothing else
grant select, insert, delete on public.message_reactions to authenticated;

grant select, insert, delete on
  public.follows, public.post_likes, public.comment_likes, public.project_likes,
  public.post_poll_options, public.post_poll_votes, public.saves,
  public.daily_pulse_votes, public.reports
  to authenticated;

grant select, insert on public.story_views, public.challenge_participants to authenticated;
grant update, delete on public.challenge_participants to authenticated;

grant select, insert, update on public.user_settings to authenticated;
-- the owner only marks a notification read or clears it; kind, actor and
-- entity are written by the server and must stay untouched
grant select, delete on public.notifications to authenticated;
grant update (is_read, deleted_at) on public.notifications to authenticated;
-- conversation_members: read state, mute and "delete from my list" only.
-- The row must not be updatable as a whole: a member could point their own
-- row at someone else's conversation and then read its messages.
grant select on public.conversation_members to authenticated;
grant update (last_read_at, is_muted, deleted_at)
  on public.conversation_members to authenticated;
grant select on public.conversations to authenticated;

-- the public face of every profile, so a private account can be found and
-- followed without exposing the rest of its row
grant select on public.profile_cards to authenticated;

-- read-only reference data
grant select on public.reserved_usernames to authenticated;

grant select on
  public.achievements, public.user_achievements, public.challenges,
  public.daily_pulses, public.daily_pulse_options, public.streaks,
  public.streak_activities
  to authenticated;

-- profiles: insert and update are column-scoped so nobody can make themselves
-- admin. is_admin is written only by server-side flows (service role), never
-- by the client: a table-level insert grant would let a user delete their
-- profile and re-insert it with is_admin = true.
grant select on public.profiles to authenticated;
grant insert (id, username, display_name, bio, country, skills,
              current_learning, github_url, portfolio_url, avatar_path,
              cover_path, is_private, updated_at)
  on public.profiles to authenticated;
grant update (username, display_name, bio, country, skills, current_learning,
              github_url, portfolio_url, avatar_path, cover_path, is_private,
              updated_at)
  on public.profiles to authenticated;

-- challenge progress is the only client-writable column; completion goes
-- through public.complete_challenge()
revoke update on public.challenge_participants from authenticated;
grant update (progress) on public.challenge_participants to authenticated;

-- rate_limit_events: no client grants at all (server-side only)

-- functions: close everything, then open only what the app must call
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.is_admin(),
  public.is_blocked_between(uuid, uuid),
  public.is_following(uuid, uuid),
  public.can_view_profile(uuid),
  public.can_view_post(uuid),
  public.can_view_project(uuid),
  public.can_view_story(uuid),
  public.story_visible_to(uuid),
  public.is_circle_member(uuid, uuid),
  public.circle_role(uuid, uuid),
  public.is_conversation_member(uuid, uuid),
  public.can_message(uuid, uuid),
  public.wants_notification(uuid, text),
  public.create_direct_conversation(uuid),
  public.invite_to_circle(uuid, uuid),
  public.complete_challenge(uuid),
  public.pulse_results(uuid),
  public.post_poll_results(uuid),
  public.set_my_timezone(text)
  to authenticated;

-- delete_my_account() stays defined but not callable from the app: it only
-- removed the profile row, which is not an account deletion, and it let a user
-- wipe their own row and re-insert one with is_admin = true. Real deletion
-- needs the auth.users row, so it goes back on this list once the server-side
-- admin flow exists.

-- ---------------------------------------------------------------------------
-- 1. Enable RLS everywhere
-- ---------------------------------------------------------------------------
alter table public.profiles              enable row level security;
alter table public.reserved_usernames    enable row level security;
alter table public.user_settings         enable row level security;
alter table public.follows               enable row level security;
alter table public.projects              enable row level security;
alter table public.posts                 enable row level security;
alter table public.post_likes            enable row level security;
alter table public.comments              enable row level security;
alter table public.comment_likes         enable row level security;
alter table public.post_poll_options     enable row level security;
alter table public.post_poll_votes       enable row level security;
alter table public.saves                 enable row level security;
alter table public.stories               enable row level security;
alter table public.story_views           enable row level security;
alter table public.circles               enable row level security;
alter table public.circle_members        enable row level security;
alter table public.circle_posts          enable row level security;
alter table public.daily_pulses          enable row level security;
alter table public.daily_pulse_options   enable row level security;
alter table public.daily_pulse_votes     enable row level security;
alter table public.streaks               enable row level security;
alter table public.streak_activities     enable row level security;
alter table public.timeline_events       enable row level security;
alter table public.project_likes         enable row level security;
alter table public.challenges            enable row level security;
alter table public.challenge_participants enable row level security;
alter table public.achievements          enable row level security;
alter table public.user_achievements     enable row level security;
alter table public.conversations         enable row level security;
alter table public.conversation_members  enable row level security;
alter table public.messages              enable row level security;
alter table public.message_reactions     enable row level security;
alter table public.notifications         enable row level security;
alter table public.reports               enable row level security;
alter table public.blocks                enable row level security;
alter table public.rate_limit_events     enable row level security;

-- ---------------------------------------------------------------------------
-- 2. Drop any existing policies so this file can be re-run safely
-- ---------------------------------------------------------------------------
do $$
declare r record;
begin
  for r in select policyname, tablename from pg_policies where schemaname = 'public'
  loop
    execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- 3. profiles / settings
-- ---------------------------------------------------------------------------
-- Basic profile data (name, avatar, bio) is readable by any signed-in user so
-- feeds and mentions can render. Content itself is gated below.
-- a private profile stays findable (name, username, photo) through
-- public.profile_cards, but its row - bio, activity, everything else - is
-- only readable by the owner and by accepted followers
create policy profiles_select on public.profiles
  for select to authenticated
  using (
    not is_private
    or id = auth.uid()
    or public.is_following(auth.uid(), id)
  );

-- a user may create their own row, never an admin one
create policy profiles_insert on public.profiles
  for insert to authenticated
  with check (id = auth.uid() and coalesce(is_admin, false) = false);

create policy profiles_update on public.profiles
  for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- the app checks a name against this list before submitting it
create policy reserved_usernames_select on public.reserved_usernames
  for select to authenticated using (true);

create policy user_settings_select on public.user_settings
  for select to authenticated using (user_id = auth.uid());

create policy user_settings_insert on public.user_settings
  for insert to authenticated with check (user_id = auth.uid());

create policy user_settings_update on public.user_settings
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 4. follows
-- ---------------------------------------------------------------------------
create policy follows_select on public.follows
  for select to authenticated
  using (
    follower_id = auth.uid()
    or following_id = auth.uid()
    or (
      public.can_view_profile(follower_id)
      and public.can_view_profile(following_id)
      and not public.is_blocked_between(auth.uid(), follower_id)
    )
  );

create policy follows_insert on public.follows
  for insert to authenticated
  with check (
    follower_id = auth.uid()
    and not public.is_blocked_between(follower_id, following_id)
  );

create policy follows_delete on public.follows
  for delete to authenticated
  using (follower_id = auth.uid() or following_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 5. projects + project likes
-- ---------------------------------------------------------------------------
create policy projects_select on public.projects
  for select to authenticated
  using (
    owner_id = auth.uid()
    or (deleted_at is null and is_public and public.can_view_profile(owner_id))
  );

create policy projects_insert on public.projects
  for insert to authenticated with check (owner_id = auth.uid());

create policy projects_update on public.projects
  for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy projects_delete on public.projects
  for delete to authenticated using (owner_id = auth.uid());

create policy project_likes_select on public.project_likes
  for select to authenticated
  using (public.can_view_project(project_id));

create policy project_likes_insert on public.project_likes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and public.can_view_project(project_id)
  );

create policy project_likes_delete on public.project_likes
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 6. posts + likes + poll
-- ---------------------------------------------------------------------------
create policy posts_select on public.posts
  for select to authenticated
  using (
    author_id = auth.uid()
    or (
      deleted_at is null
      and public.can_view_profile(author_id)
      and (visibility = 'public' or public.is_following(auth.uid(), author_id))
    )
  );

create policy posts_insert on public.posts
  for insert to authenticated with check (author_id = auth.uid());

create policy posts_update on public.posts
  for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy posts_delete on public.posts
  for delete to authenticated using (author_id = auth.uid());

create policy post_likes_select on public.post_likes
  for select to authenticated
  using (public.can_view_post(post_id));

create policy post_likes_insert on public.post_likes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and public.can_view_post(post_id)
  );

create policy post_likes_delete on public.post_likes
  for delete to authenticated using (user_id = auth.uid());

create policy post_poll_options_select on public.post_poll_options
  for select to authenticated
  using (public.can_view_post(post_id));

create policy post_poll_options_insert on public.post_poll_options
  for insert to authenticated
  with check (exists (
    select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()
  ));

create policy post_poll_options_delete on public.post_poll_options
  for delete to authenticated
  using (exists (
    select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()
  ));

-- own vote only; totals come from public.post_poll_results()
create policy post_poll_votes_select on public.post_poll_votes
  for select to authenticated using (user_id = auth.uid());

create policy post_poll_votes_insert on public.post_poll_votes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.posts p where p.id = post_id)
  );

create policy post_poll_votes_delete on public.post_poll_votes
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 7. comments + comment likes
-- ---------------------------------------------------------------------------
create policy comments_select on public.comments
  for select to authenticated
  using (
    author_id = auth.uid()
    or (
      deleted_at is null
      and (public.can_view_post(post_id) or public.can_view_project(project_id))
    )
  );

create policy comments_insert on public.comments
  for insert to authenticated
  with check (
    author_id = auth.uid()
    and (public.can_view_post(post_id) or public.can_view_project(project_id))
  );

create policy comments_update on public.comments
  for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());

-- author can delete their comment; the post owner can moderate comments
create policy comments_delete on public.comments
  for delete to authenticated
  using (
    author_id = auth.uid()
    or (post_id is not null and exists (
      select 1 from public.posts p where p.id = post_id and p.author_id = auth.uid()))
  );

create policy comment_likes_select on public.comment_likes
  for select to authenticated
  using (exists (
    select 1 from public.comments c
     where c.id = comment_id
       and (
         c.author_id = auth.uid()
         or (
           c.deleted_at is null
           and (public.can_view_post(c.post_id) or public.can_view_project(c.project_id))
         )
       )
  ));

create policy comment_likes_insert on public.comment_likes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.comments c
       where c.id = comment_id
         and c.deleted_at is null
         and (public.can_view_post(c.post_id) or public.can_view_project(c.project_id))
    )
  );

create policy comment_likes_delete on public.comment_likes
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 8. saves
-- ---------------------------------------------------------------------------
create policy saves_select on public.saves
  for select to authenticated using (user_id = auth.uid());

create policy saves_insert on public.saves
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and (
      (post_id is not null and exists (select 1 from public.posts p where p.id = post_id))
      or (project_id is not null and exists (select 1 from public.projects p where p.id = project_id))
    )
  );

create policy saves_delete on public.saves
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 9. stories + views
-- ---------------------------------------------------------------------------
-- visibility is computed from the row itself (never by re-reading stories),
-- so INSERT ... RETURNING id works for the author
create policy stories_select on public.stories
  for select to authenticated
  using (
    author_id = auth.uid()
    or (deleted_at is null and expires_at > now() and public.story_visible_to(author_id))
  );

create policy stories_insert on public.stories
  for insert to authenticated with check (author_id = auth.uid());

create policy stories_update on public.stories
  for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy stories_delete on public.stories
  for delete to authenticated using (author_id = auth.uid());

-- a viewer sees their own view row; the author sees the whole viewer list
create policy story_views_select on public.story_views
  for select to authenticated
  using (
    viewer_id = auth.uid()
    or exists (select 1 from public.stories s where s.id = story_id and s.author_id = auth.uid())
  );

create policy story_views_insert on public.story_views
  for insert to authenticated
  with check (viewer_id = auth.uid() and public.can_view_story(story_id));

-- ---------------------------------------------------------------------------
-- 10. circles
-- ---------------------------------------------------------------------------
create policy circles_select on public.circles
  for select to authenticated using (deleted_at is null or owner_id = auth.uid());

create policy circles_insert on public.circles
  for insert to authenticated with check (owner_id = auth.uid());

create policy circles_update on public.circles
  for update to authenticated
  using (owner_id = auth.uid() or public.circle_role(id, auth.uid()) = 'moderator')
  with check (owner_id = auth.uid() or public.circle_role(id, auth.uid()) = 'moderator');

create policy circles_delete on public.circles
  for delete to authenticated using (owner_id = auth.uid());

-- joining a public circle is open; a private circle needs an invitation
create policy circle_members_select on public.circle_members
  for select to authenticated
  using (
    public.is_circle_member(circle_id, auth.uid())
    or exists (
      select 1 from public.circles c
       where c.id = circle_id and not c.is_private and c.deleted_at is null
    )
  );

create policy circle_members_insert on public.circle_members
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and (
      exists (select 1 from public.circles c where c.id = circle_id and not c.is_private)
      or exists (select 1 from public.circles c where c.id = circle_id and c.owner_id = auth.uid())
      or exists (
        select 1 from public.notifications n
         where n.user_id = auth.uid()
           and n.kind = 'circle_invitation'
           and n.entity_id = circle_id
           and n.deleted_at is null
      )
    )
  );

-- only the circle owner changes roles (moderators are appointed by the owner)
create policy circle_members_update on public.circle_members
  for update to authenticated
  using (exists (select 1 from public.circles c where c.id = circle_id and c.owner_id = auth.uid()))
  with check (exists (select 1 from public.circles c where c.id = circle_id and c.owner_id = auth.uid()));

create policy circle_members_delete on public.circle_members
  for delete to authenticated
  using (
    user_id = auth.uid()
    or public.circle_role(circle_id, auth.uid()) in ('owner','moderator')
  );

create policy circle_posts_select on public.circle_posts
  for select to authenticated
  using (
    author_id = auth.uid()
    or (deleted_at is null and public.is_circle_member(circle_id, auth.uid()))
  );

create policy circle_posts_insert on public.circle_posts
  for insert to authenticated
  with check (author_id = auth.uid() and public.is_circle_member(circle_id, auth.uid()));

create policy circle_posts_update on public.circle_posts
  for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());

create policy circle_posts_delete on public.circle_posts
  for delete to authenticated
  using (
    author_id = auth.uid()
    or public.circle_role(circle_id, auth.uid()) in ('owner','moderator')
  );

-- ---------------------------------------------------------------------------
-- 11. daily pulse
-- ---------------------------------------------------------------------------
create policy daily_pulses_select on public.daily_pulses
  for select to authenticated using (true);

create policy daily_pulses_admin_write on public.daily_pulses
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy daily_pulse_options_select on public.daily_pulse_options
  for select to authenticated using (true);

create policy daily_pulse_options_admin_write on public.daily_pulse_options
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- one vote per user per pulse (primary key); totals via public.pulse_results()
create policy daily_pulse_votes_select on public.daily_pulse_votes
  for select to authenticated using (user_id = auth.uid());

create policy daily_pulse_votes_insert on public.daily_pulse_votes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.daily_pulses p where p.id = pulse_id and p.is_active)
  );

create policy daily_pulse_votes_delete on public.daily_pulse_votes
  for delete to authenticated
  using (
    user_id = auth.uid()
    and exists (select 1 from public.daily_pulses p where p.id = pulse_id and p.is_active)
  );

-- ---------------------------------------------------------------------------
-- 12. streaks  (read only for clients: the server computes them)
-- ---------------------------------------------------------------------------
create policy streaks_select on public.streaks
  for select to authenticated
  using (user_id = auth.uid() or public.can_view_profile(user_id));

create policy streak_activities_select on public.streak_activities
  for select to authenticated
  using (user_id = auth.uid() or public.can_view_profile(user_id));

-- ---------------------------------------------------------------------------
-- 13. timeline
-- ---------------------------------------------------------------------------
create policy timeline_events_select on public.timeline_events
  for select to authenticated
  using (
    user_id = auth.uid()
    or (deleted_at is null and is_public and public.can_view_profile(user_id))
  );

create policy timeline_events_insert on public.timeline_events
  for insert to authenticated with check (user_id = auth.uid());

create policy timeline_events_update on public.timeline_events
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy timeline_events_delete on public.timeline_events
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 14. challenges + achievements
-- ---------------------------------------------------------------------------
create policy challenges_select on public.challenges
  for select to authenticated using (is_active or public.is_admin());

create policy challenges_admin_write on public.challenges
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy challenge_participants_select on public.challenge_participants
  for select to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.challenges c
       where c.id = challenge_id and c.is_active
    )
  );

create policy challenge_participants_insert on public.challenge_participants
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.challenges c where c.id = challenge_id and c.is_active)
  );

create policy challenge_participants_update on public.challenge_participants
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy challenge_participants_delete on public.challenge_participants
  for delete to authenticated using (user_id = auth.uid());

create policy achievements_select on public.achievements
  for select to authenticated using (true);

create policy achievements_admin_write on public.achievements
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- badges are awarded by the server only; users just read them
create policy user_achievements_select on public.user_achievements
  for select to authenticated
  using (user_id = auth.uid() or public.can_view_profile(user_id));

-- ---------------------------------------------------------------------------
-- 15. messages
-- ---------------------------------------------------------------------------
create policy conversations_select on public.conversations
  for select to authenticated using (public.is_conversation_member(id, auth.uid()));

create policy conversation_members_select on public.conversation_members
  for select to authenticated
  using (user_id = auth.uid() or public.is_conversation_member(conversation_id, auth.uid()));

-- read state, mute, and "delete from my list" only
create policy conversation_members_update on public.conversation_members
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy messages_select on public.messages
  for select to authenticated
  using (
    sender_id = auth.uid()
    or (deleted_at is null and public.is_conversation_member(conversation_id, auth.uid()))
  );

create policy messages_insert on public.messages
  for insert to authenticated
  with check (
    sender_id = auth.uid()
    and public.is_conversation_member(conversation_id, auth.uid())
    and not exists (
      select 1 from public.conversation_members m
       where m.conversation_id = conversation_id
         and m.user_id <> auth.uid()
         and public.is_blocked_between(auth.uid(), m.user_id)
    )
  );

create policy messages_update on public.messages
  for update to authenticated
  using (sender_id = auth.uid()) with check (sender_id = auth.uid());

create policy messages_delete on public.messages
  for delete to authenticated using (sender_id = auth.uid());

-- reactions: readable by whoever can read the message, removable by their owner
create policy message_reactions_select on public.message_reactions
  for select to authenticated
  using (
    exists (
      select 1 from public.messages m
       where m.id = message_id
         and (
           m.sender_id = auth.uid()
           or (m.deleted_at is null and public.is_conversation_member(m.conversation_id, auth.uid()))
         )
    )
  );

create policy message_reactions_insert on public.message_reactions
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.messages m
       where m.id = message_id
         and m.deleted_at is null
         and public.is_conversation_member(m.conversation_id, auth.uid())
    )
  );

create policy message_reactions_delete on public.message_reactions
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 16. notifications  (server writes them; the owner reads and clears them)
-- ---------------------------------------------------------------------------
create policy notifications_select on public.notifications
  for select to authenticated using (user_id = auth.uid());

create policy notifications_update on public.notifications
  for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy notifications_delete on public.notifications
  for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 17. reports + blocks
-- ---------------------------------------------------------------------------
create policy reports_select on public.reports
  for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());

create policy reports_insert on public.reports
  for insert to authenticated with check (reporter_id = auth.uid());

create policy reports_update on public.reports
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy blocks_select on public.blocks
  for select to authenticated
  using (blocker_id = auth.uid() or blocked_id = auth.uid());

create policy blocks_insert on public.blocks
  for insert to authenticated with check (blocker_id = auth.uid());

create policy blocks_delete on public.blocks
  for delete to authenticated using (blocker_id = auth.uid());

-- ---------------------------------------------------------------------------
-- 18. rate_limit_events: RLS on, no policy, no grant = closed to clients
-- ---------------------------------------------------------------------------
