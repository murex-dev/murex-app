-- ============================================================================
-- MuRex app - Storage buckets and object policies
-- Run after schema.sql and rls.sql. Spec: SPEC.md section 24 (storage)
--
-- Buckets: avatars, covers, posts, stories, projects
-- Path layout: <user_id>/<file>  - the first folder is always the owner's id,
-- so a user can only write inside their own folder. The image_path checks in
-- schema.sql enforce the same rule at table level.
--
-- Size and type limits are set on the bucket, so the API rejects oversized or
-- wrong-type uploads before anything is stored (free plan protection).
-- No video in v1: only image mime types are allowed anywhere.
-- ============================================================================

alter table storage.objects enable row level security;

-- ---------------------------------------------------------------------------
-- 1. Buckets
--    avatars / covers / posts / projects are public-read: they hold content
--    that is meant to be shown in feeds, and a public URL keeps the free plan
--    fast. stories is PRIVATE, because story privacy settings are per user.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars',  'avatars',  true,  2 * 1024 * 1024, array['image/jpeg','image/png','image/webp']),
  ('covers',   'covers',   true,  4 * 1024 * 1024, array['image/jpeg','image/png','image/webp']),
  ('posts',    'posts',    true,  5 * 1024 * 1024, array['image/jpeg','image/png','image/webp']),
  ('projects', 'projects', true,  4 * 1024 * 1024, array['image/jpeg','image/png','image/webp']),
  ('stories',  'stories',  false, 5 * 1024 * 1024, array['image/jpeg','image/png','image/webp']),
  ('chat',     'chat',     false, 8 * 1024 * 1024, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public             = excluded.public,
      file_size_limit    = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- ---------------------------------------------------------------------------
-- 2. Remove older versions of these policies (re-runnable)
-- ---------------------------------------------------------------------------
drop policy if exists murex_avatars_read    on storage.objects;
drop policy if exists murex_avatars_write   on storage.objects;
drop policy if exists murex_avatars_change  on storage.objects;
drop policy if exists murex_covers_read     on storage.objects;
drop policy if exists murex_covers_write    on storage.objects;
drop policy if exists murex_covers_change   on storage.objects;
drop policy if exists murex_posts_read      on storage.objects;
drop policy if exists murex_posts_write     on storage.objects;
drop policy if exists murex_posts_change    on storage.objects;
drop policy if exists murex_projects_read   on storage.objects;
drop policy if exists murex_projects_write  on storage.objects;
drop policy if exists murex_projects_change on storage.objects;
drop policy if exists murex_stories_read    on storage.objects;
drop policy if exists murex_stories_write   on storage.objects;
drop policy if exists murex_stories_change  on storage.objects;
drop policy if exists murex_own_delete      on storage.objects;

-- ---------------------------------------------------------------------------
-- 3. Public buckets: read for any signed-in user, write only in own folder
-- ---------------------------------------------------------------------------
create policy murex_avatars_read on storage.objects
  for select to authenticated using (bucket_id = 'avatars');

create policy murex_avatars_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_avatars_change on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_covers_read on storage.objects
  for select to authenticated using (bucket_id = 'covers');

create policy murex_covers_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'covers' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_covers_change on storage.objects
  for update to authenticated
  using (bucket_id = 'covers' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'covers' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_posts_read on storage.objects
  for select to authenticated using (bucket_id = 'posts');

create policy murex_posts_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'posts' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_posts_change on storage.objects
  for update to authenticated
  using (bucket_id = 'posts' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'posts' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_projects_read on storage.objects
  for select to authenticated using (bucket_id = 'projects');

create policy murex_projects_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'projects' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_projects_change on storage.objects
  for update to authenticated
  using (bucket_id = 'projects' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'projects' and (storage.foldername(name))[1] = auth.uid()::text);

-- ---------------------------------------------------------------------------
-- 4. Stories bucket: private. Read only when the story row says this caller
--    may see it (author, privacy setting, block list, not expired).
--    The app reads it with a short-lived signed URL.
-- ---------------------------------------------------------------------------
create policy murex_stories_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'stories'
    and exists (
      select 1 from public.stories s
       where s.image_path = storage.objects.name
         and public.can_view_story(s.id)
    )
  );

create policy murex_stories_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'stories' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_stories_change on storage.objects
  for update to authenticated
  using (bucket_id = 'stories' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'stories' and (storage.foldername(name))[1] = auth.uid()::text);

-- Deletion of every object a user owns is allowed through the same folder rule
create policy murex_own_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id in ('avatars','covers','posts','projects','stories')
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ---------------------------------------------------------------------------
-- 6. Chat images: private bucket. Any signed-in user may read (the app signs
--    a short-lived URL per message), but a user may only write or delete
--    inside their own folder, which matches messages.image_path's rule that
--    the first path segment is the sender's id.
-- ---------------------------------------------------------------------------
drop policy if exists murex_chat_read   on storage.objects;
drop policy if exists murex_chat_write  on storage.objects;
drop policy if exists murex_chat_change on storage.objects;

create policy murex_chat_read on storage.objects
  for select to authenticated using (bucket_id = 'chat');

create policy murex_chat_write on storage.objects
  for insert to authenticated
  with check (bucket_id = 'chat' and (storage.foldername(name))[1] = auth.uid()::text);

create policy murex_chat_change on storage.objects
  for delete to authenticated
  using (bucket_id = 'chat' and (storage.foldername(name))[1] = auth.uid()::text);
