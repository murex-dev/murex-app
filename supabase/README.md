# قاعدة بيانات MuRex (Supabase)

هذا المجلد يحتوي مخطط قاعدة البيانات الجديدة لتطبيق MuRex، جاهزًا للمراجعة والتطبيق على مشروع Supabase الجديد `murex-app`
(`https://rzxrbzohomnuqztjxagp.supabase.co`). لا يوجد هنا أي مفتاح سري، ولا Service Role Key، ولا أي بيانات تجريبية.

This folder holds the database layer described in `SPEC.md` sections 23, 24, 29 and 32. Nothing here is applied yet:
you review it, then run it on the new Supabase project.

## الملفات وترتيب التطبيق (apply order)

| # | File | What it creates |
|---|------|-----------------|
| 1 | `schema.sql` | 34 tables, indexes, constraints, helper functions, triggers (streaks, achievements, notifications, rate limits), and the RPCs the app calls |
| 2 | `rls.sql` | grants, `enable row level security` on every table, and explicit SELECT / INSERT / UPDATE / DELETE policies |
| 3 | `storage.sql` | the five storage buckets with size + mime limits, and object policies that keep every user inside their own folder |

Apply them **in that order**, in the Supabase SQL editor, or with the CLI:

```bash
supabase link --project-ref rzxrbzohomnuqztjxagp
psql "$SUPABASE_DB_URL" -f supabase/schema.sql
psql "$SUPABASE_DB_URL" -f supabase/rls.sql
psql "$SUPABASE_DB_URL" -f supabase/storage.sql
```

The three files are written to be re-runnable: tables use `if not exists`, functions use `create or replace`,
triggers and policies are dropped and recreated first. `schema.sql` must run once on an empty database
(it does not migrate existing data).

## What the schema covers

- **30 tables from section 23**, same names: `profiles` … `blocks`.
- **4 helper tables** the spec allows ("يمكن إضافة جداول مساعدة عند الضرورة"):
  - `post_poll_options` / `post_poll_votes` - the "Poll" post type needs real rows, not a JSON blob, so a vote can be
    unique per user and counted correctly.
  - `saves` - "Save" exists for both posts and projects; one table with a check that exactly one target is set.
  - `rate_limit_events` - the server-side rate limiter required by section 29.
- **Comments** cover both posts and projects in one table (`post_id` xor `project_id`), with replies via
  `parent_comment_id`, so section 20's project comments do not need a second table.
- **Defaults**: `who_can_message` starts at `everyone` so two developers can message each other before they follow each
  other; `who_can_view_stories` starts at `followers`. Both are one-line defaults in `schema.sql` if you want the other
  way round.
- **Delete is soft**: `deleted_at` rows disappear for everyone else but stay visible to their owner, which is what makes
  a client-side delete possible under RLS at all (Postgres refuses an update that makes a row invisible to its own
  author). Purge old rows with a scheduled job when you want them gone for good.
- **Integrity**: UUID keys, real foreign keys with cascade rules, unique constraints on every duplicate-prone action
  (one like per user per post, one vote per user per poll, one follow per pair, one report per user per target),
  text length checks, `created_at`/`updated_at`, and `deleted_at` soft delete where the app needs history.
- **Storage paths are validated in the table**: every `image_path` / `cover_path` / `avatar_path` check forces the first
  path segment to equal the owner's user id, so a row cannot point at another user's file.
- **Server-side only**: streaks, streak activities, awarded achievements, notifications, rate limits and conversation
  creation have no client write path at all. They are written by `SECURITY DEFINER` functions and triggers.
- **Privacy and blocks are enforced in the database**: private profiles, `who_can_message`, `who_can_view_stories`,
  blocked users, circle membership and conversation membership are all checked in policies, not in the Flutter UI.
- **Storage**: `avatars` 2 MB, `covers` / `projects` 4 MB, `posts` / `stories` 5 MB, images only
  (`jpeg`, `png`, `webp`), no video. `stories` is a **private** bucket read through short-lived signed URLs, because
  story visibility is per user; the other four are public-read so feeds stay cheap on the free plan.

## Functions the app calls (RPC)

| Function | Purpose |
|----------|---------|
| `create_direct_conversation(other_user)` | creates or reopens a 1:1 conversation, respecting blocks and `who_can_message` |
| `invite_to_circle(circle, user)` | invitation row for a private circle (joining a private circle requires it) |
| `complete_challenge(challenge)` | server marks the challenge completed, then awards the badge |
| `pulse_results(pulse)` / `post_poll_results(post)` | vote totals without exposing who voted |
| `set_my_timezone(tz)` | sets the timezone used for the streak day boundary (validated) |
| `delete_my_account()` | deletes the profile and everything cascading from it |

`award_achievement`, `record_streak_activity` and the trigger functions are **not** callable by the app: `execute` is
revoked from `anon` and `authenticated`.

## Things you must do outside these files

1. **Auth settings**: enable email confirmation, set the site URL, and if you want Google Sign-In add it as an extra
   provider (section 9: never the only way in).
2. **Achievement definitions**: `achievements` is empty on purpose (no dummy data). The codes the triggers look for are
   `first_post`, `first_project`, `streak_7`, `first_circle`, `project_completed`, `challenge_completed`.
   Insert the rows from the admin panel; until a code exists, awarding it is a silent no-op.
3. **Daily Pulse questions**: `daily_pulses` is empty for the same reason. One row per day (`pulse_date` is unique),
   options in `daily_pulse_options`.
4. **Account deletion**: `delete_my_account()` removes the profile and all content, but the `auth.users` row needs the
   service-role key, which must never ship in the app. Do that step in a server-side function or from the admin panel.
5. **First admin**: `profiles.is_admin` cannot be set by a user (the column is outside their update grant). Flip the
   first one with the SQL editor: `update public.profiles set is_admin = true where username = '...';`

## Known limits, stated honestly

- **Public image buckets**: `avatars`, `covers`, `posts`, `projects` are public-read, so anyone holding the URL can view
  the image even if the post is later deleted or the account turns private. Paths are random UUIDs and the tables still
  gate the rows, but the bytes are public. If per-post image privacy is required, move `posts` to a private bucket with
  signed URLs; it costs one extra round trip per image.
- **"Hide post"** is not a table: it is a per-device feed preference in v1, not a server rule.
- **Story views do not create notifications** (only counts and the viewer list), to respect section 19's rule against
  notification spam.
- **Private circle invitations** are stored as a `notifications` row of kind `circle_invitation`; that row is the
  permission the join policy checks. Deleting the notification withdraws the invitation.
- **Push notifications** are not set up (section 19 makes FCM optional); `user_settings.push_enabled` is only a flag.

## Testing note

These three files were run end to end on a local PostgreSQL 16 instance (with stand-in `auth.users` and
`storage.objects` tables) before handing them over: they apply cleanly on an empty database, they re-apply cleanly on a
populated one, and the policies were exercised as real users (private profile, follow, block, story privacy, private
circle invitation, circle capacity, duplicate like/vote, rate limits, soft delete, storage folder isolation, account
deletion). Apply the auth trigger (`on_auth_user_created` on `auth.users`) as the `postgres` role, which is what the
SQL editor uses by default.

## How to verify after applying

```sql
-- 34 tables, all with RLS on
select count(*) from pg_tables where schemaname = 'public';
select tablename from pg_tables where schemaname = 'public' and not rowsecurity;

-- no policy anywhere that allows everything
select tablename, policyname, cmd from pg_policies where schemaname = 'public' and qual = 'true' and cmd <> 'SELECT';

-- anon must reach nothing
set role anon;
select count(*) from public.profiles;  -- expect: permission denied
reset role;
```
