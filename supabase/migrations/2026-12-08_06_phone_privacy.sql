-- 2026-12-08_06_phone_privacy.sql
-- The phone number, kept where a number can be kept safely.
--
-- profiles is readable by anyone who can read the table, so a phone column
-- there is readable by the same query that lists a feed. A display flag does
-- not fix that: the number is still in the row. So the number lives in its own
-- table, and the row itself is only visible to its owner or to a signed-in
-- person when the owner chose to show it. Nothing reads a phone column off
-- profiles, because there is none.
--
-- Apply after 05. Re-runnable.

begin;

-- 1. If an earlier draft of 05 was applied anywhere, take the readable column
--    back out before the number moves.
alter table public.profiles drop column if exists phone;
alter table public.profiles drop column if exists phone_visible;

-- 2. One number per account, in its own row.
create table if not exists public.profile_phones (
  user_id    uuid primary key references public.profiles (id) on delete cascade,
  -- E.164 only: a plus, a country code, and 7 to 14 more digits, so the number
  -- can actually be dialled from the app
  phone      text not null check (phone ~ '^\+[1-9][0-9]{7,14}$'),
  -- the owner's choice to show it on their profile; not a permission
  visible    boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- one number, one account: a second profile claiming the same number fails
-- with a duplicate error instead of silently splitting an identity
create unique index if not exists profile_phones_number_key
  on public.profile_phones (phone);

alter table public.profile_phones enable row level security;

-- 3. Who can see a number.
drop policy if exists profile_phones_owner_read on public.profile_phones;
create policy profile_phones_owner_read on public.profile_phones
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists profile_phones_visible_read on public.profile_phones;
create policy profile_phones_visible_read on public.profile_phones
  for select to authenticated
  using (visible);

-- 4. Only the owner writes their own row, and only their own.
drop policy if exists profile_phones_owner_insert on public.profile_phones;
create policy profile_phones_owner_insert on public.profile_phones
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists profile_phones_owner_update on public.profile_phones;
create policy profile_phones_owner_update on public.profile_phones
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists profile_phones_owner_delete on public.profile_phones;
create policy profile_phones_owner_delete on public.profile_phones
  for delete to authenticated
  using (user_id = auth.uid());

-- 5. A read surface for the app: the numbers people chose to show. The view
--    runs as the caller, so the policies above still decide what comes back.
create or replace view public.profile_contacts
with (security_invoker = true) as
select user_id, phone
  from public.profile_phones
 where visible;

grant select on public.profile_contacts to authenticated;

comment on table public.profile_phones is
  'A phone number and whether it is shown. Owner-only writes; visible rows readable by signed-in people.';

commit;
