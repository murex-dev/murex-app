-- 2026-12-08_05_profile_contact.sql
-- What a profile needs to be reachable and credible, and does not have yet:
-- a phone number and the links people actually send when they want work.
--
-- Run after 01 (account_type / specialty / work_kind / city). Nothing here
-- depends on 02, 03 or 04, so it is safe in any order after 01.
--
-- PRIVACY, read before applying: profiles are readable by anyone who can read
-- the table, so `phone` is readable too. `phone_visible` is what the app shows;
-- it is not a permission. If the number must be private from other users, the
-- next step is revoking select on the column and exposing it through a view or
-- an RPC that checks the flag, and that also means no screen may read the
-- column directly.

begin;

alter table public.profiles
  -- E.164 only: a plus, a country code, and 7 to 14 more digits. A number
  -- stored any other way cannot be dialled from the app.
  add column if not exists phone text,
  add column if not exists phone_visible boolean not null default false,
  add column if not exists linkedin_url text,
  add column if not exists website_url text,
  add column if not exists x_url text;

alter table public.profiles drop constraint if exists profiles_phone_check;
alter table public.profiles add constraint profiles_phone_check
  check (phone is null or phone ~ '^\+[1-9][0-9]{7,14}$');

alter table public.profiles drop constraint if exists profiles_linkedin_url_check;
alter table public.profiles add constraint profiles_linkedin_url_check
  check (linkedin_url is null
         or linkedin_url ~ '^https://([a-z]{2,3}\.)?linkedin\.com/');

alter table public.profiles drop constraint if exists profiles_website_url_check;
alter table public.profiles add constraint profiles_website_url_check
  check (website_url is null or website_url ~ '^https://');

alter table public.profiles drop constraint if exists profiles_x_url_check;
alter table public.profiles add constraint profiles_x_url_check
  check (x_url is null
         or x_url ~ '^https://([a-z]{2,3}\.)?(x|twitter)\.com/');

-- one number, one account: a second profile claiming the same number fails
-- with a duplicate error instead of silently splitting an identity
create unique index if not exists profiles_phone_unique
  on public.profiles (phone)
  where phone is not null;

comment on column public.profiles.phone is
  'E.164 number, unique. Shown only when phone_visible is true.';
comment on column public.profiles.phone_visible is
  'Whether the app shows the number on the profile. Not a permission: the column itself is readable.';

commit;
