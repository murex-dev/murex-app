-- 08 - a deleted post disappears everywhere
--
-- Muse: the app deletes a post by setting deleted_at (a soft delete), and the
-- select policy let the author keep reading their own row even after deleting
-- it. With feed screens that also read posts without filtering deleted_at, the
-- post vanished from the screen that deleted it and stayed everywhere else.
--
-- This makes a deleted row invisible to everybody, its author included, so no
-- read path can bring it back. The app now also filters deleted_at on every
-- posts query; that is a second line, not the fix.
--
-- Re-runnable: the policy is dropped first and the function is replaced.

begin;

drop policy if exists posts_select on public.posts;
create policy posts_select on public.posts
  for select to authenticated
  using (
    deleted_at is null
    and public.can_view_profile(author_id)
    and (
      author_id = auth.uid()
      or visibility = 'public'
      or public.is_following(auth.uid(), author_id)
    )
  );

-- likes and comments ask this function whether the post is readable, so the
-- deleted row has to be excluded here too, not only in the policy above
create or replace function public.can_view_post(p_post uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from public.posts p
     where p.id = p_post
       and p.deleted_at is null
       and public.can_view_profile(p.author_id)
       and (
         p.author_id = auth.uid()
         or p.visibility = 'public'
         or public.is_following(auth.uid(), p.author_id)
       )
  );
$$;

commit;
