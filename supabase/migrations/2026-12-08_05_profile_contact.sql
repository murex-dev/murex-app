-- 2026-12-08_05_profile_contact.sql
-- The links a profile is missing: the ones people actually send when they want
-- work. The phone number is NOT here: a readable column on a table anyone can
-- read would expose every number to one query, so it lives in its own table
-- with its own policies, in 06_phone_privacy.sql. Apply both.
--
-- Run after 01 (account_type / specialty / work_kind / city). Nothing here
-- depends on 02, 03 or 04, so it is safe in any order after 01.

begin;

alter table public.profiles
  add column if not exists linkedin_url text,
  add column if not exists website_url text,
  add column if not exists x_url text;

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

commit;
