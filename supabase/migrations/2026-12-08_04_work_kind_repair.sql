-- 2026-12-08_04_work_kind_repair.sql
-- One owner for profiles.work_kind.
--
-- The two earlier files disagreed about what this column means:
--   01_account_type.sql    work_kind = the kind of work a business owner has
--                          ('company', 'project', 'hiring')
--   02_settings_expansion  work_kind = the kind of employment someone wants
--                          ('full_time', 'part_time', 'freelance', 'internship',
--                           'contract'), added only `if not exists`
-- Depending on which file ran first, the database ended up with one of the two
-- value sets, or with neither. This file settles it: the column keeps the
-- meaning the app actually writes, and 02's employment set is not used by any
-- screen.
--
-- Runs after 01, 02 and 03. Re-runnable: the constraint is dropped by name and
-- recreated, and the row fix only touches values the new constraint rejects.

begin;

-- 1. Any row holding an employment value from 02 becomes null: that value was
--    never shown or written by a screen, and it is not a valid answer to "what
--    kind of work does this business owner have".
update public.profiles
   set work_kind = null
 where work_kind is not null
   and work_kind not in ('company', 'project', 'hiring');

-- 2. One constraint, one value set, whatever was there before.
alter table public.profiles drop constraint if exists profiles_work_kind_check;

alter table public.profiles
  add constraint profiles_work_kind_check
  check (work_kind is null
         or work_kind in ('company', 'project', 'hiring'));

-- 3. The column belongs to the business branch only, and it is only reachable
--    from the sign-up metadata that 01's trigger reads.
comment on column public.profiles.work_kind is
  'Business owners only: company, project or hiring. Null for skill owners.';

commit;
