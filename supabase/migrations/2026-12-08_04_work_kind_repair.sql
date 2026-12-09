-- 2026-12-08_04_work_kind_repair.sql
-- One meaning per column on profiles.
--
-- The two earlier files disagreed about work_kind:
--   01_account_type.sql    work_kind = what a business owner has
--                          ('company', 'project', 'hiring')
--   02_settings_expansion  work_kind = the employment someone wants
--                          ('full_time', 'part_time', 'freelance',
--                           'internship', 'contract'), added only
--                          `if not exists`, so its constraint was skipped
--                          once 01's was already on the column.
--
-- Muse settled it in issue #1 (2026-12-08): work_kind keeps the employment
-- meaning from 02, and the business owner's value moves to business_kind, so
-- no row loses what it held and no write fails on an old constraint.
--
-- Runs after 01, 02 and 03. Re-runnable: every statement is guarded.

begin;

-- ── 1. the business owner's value gets its own column ───────────────────────
alter table public.profiles
  add column if not exists business_kind text;

update public.profiles
   set business_kind = work_kind,
       work_kind     = null
 where work_kind in ('company', 'project', 'hiring')
   and business_kind is null;

-- ── 1b. repair whatever is already in the table ─────────────────────────────
-- The constraint below cannot be added while any existing row holds a value
-- outside its list, and this table has rows nobody here seeded. So every value
-- that fits neither meaning is cleared before the constraint is added: a value
-- we cannot classify is dropped, never guessed at. A business owner keeps the
-- business kind and loses the skill-side values, a skill owner the reverse.
update public.profiles
   set work_kind = null
 where work_kind is not null
   and work_kind not in
       ('full_time', 'part_time', 'freelance', 'internship', 'contract');

update public.profiles
   set business_kind = null
 where business_kind is not null
   and business_kind not in ('company', 'project', 'hiring');

update public.profiles set specialty = null
 where account_type = 'business' and specialty is not null;

update public.profiles set work_kind = null
 where account_type = 'business' and work_kind is not null;

update public.profiles set business_kind = null
 where account_type = 'skill' and business_kind is not null;

-- ── 2. one constraint per meaning ───────────────────────────────────────────
alter table public.profiles drop constraint if exists profiles_work_kind_check;
alter table public.profiles
  add constraint profiles_work_kind_check
  check (work_kind is null or work_kind in
    ('full_time', 'part_time', 'freelance', 'internship', 'contract'));

alter table public.profiles drop constraint if exists profiles_business_kind_check;
alter table public.profiles
  add constraint profiles_business_kind_check
  check (business_kind is null or business_kind in ('company', 'project', 'hiring'));

-- ── 3. the two branches still never mix ─────────────────────────────────────
-- A skill owner carries the employment they want and no business kind; a
-- business owner carries the business kind and neither an employment type nor
-- a specialty.
alter table public.profiles drop constraint if exists profiles_account_shape;
alter table public.profiles
  add constraint profiles_account_shape
  check (
    account_type is null
    or (account_type = 'skill' and business_kind is null)
    or (account_type = 'business' and specialty is null and work_kind is null)
  );

comment on column public.profiles.work_kind is
  'The employment someone is looking for: full_time, part_time, freelance, internship or contract.';
comment on column public.profiles.business_kind is
  'Business owners only: company, project or hiring. Null for skill owners.';

-- ── 4. grants: profiles is column-level granted, so name the new column ─────
grant select (business_kind) on public.profiles to authenticated;
grant update (business_kind) on public.profiles to authenticated;

-- ── 5. sign-up writes each value to its own column ──────────────────────────
-- Same function as 01, with the split applied: the metadata may carry
-- business_kind and work_kind, and each branch keeps only its own.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_username text := lower(coalesce(new.raw_user_meta_data ->> 'username', ''));
  v_display  text;
  v_base     text;
  v_n        int := 0;
  v_account_type text := coalesce(nullif(btrim(new.raw_user_meta_data ->> 'account_type'), ''), 'skill');
  v_specialty text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'specialty', '')), '');
  v_work_kind text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'work_kind', '')), '');
  v_business_kind text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'business_kind', '')), '');
  v_years int := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'years_experience', '')), '')::int;
  v_country text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'country', '')), '');
  v_city text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'city', '')), '');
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

  -- one branch only: the value that does not belong to it is dropped, never
  -- stored next to the wrong account type
  if v_account_type = 'skill' then
    v_business_kind := null;
    if v_work_kind not in ('full_time', 'part_time', 'freelance', 'internship', 'contract') then
      v_work_kind := null;
    end if;
    if v_specialty not in ('developer', 'designer', 'marketing', 'content') then
      v_specialty := null;
    end if;
  else
    v_specialty := null;
    v_work_kind := null;
    if v_business_kind not in ('company', 'project', 'hiring') then
      v_business_kind := null;
    end if;
  end if;
  if v_years is not null and (v_years < 0 or v_years > 60) then
    v_years := null;
  end if;

  begin
    insert into public.profiles
      (id, username, display_name, account_type, specialty, work_kind,
       business_kind, years_experience, country, city)
    values
      (new.id, v_username, v_display, v_account_type, v_specialty, v_work_kind,
       v_business_kind, v_years, v_country, v_city);
  exception when unique_violation then
    -- only a name the user picked can be "taken"; a generated one just retries
    if coalesce(new.raw_user_meta_data ->> 'username', '') <> '' then
      raise exception 'username_taken: this username is already in use' using errcode = 'P0001';
    end if;
    v_username := left(v_base, 16) || '_' || substr(md5(random()::text), 1, 8);
    insert into public.profiles
      (id, username, display_name, account_type, specialty, work_kind,
       business_kind, years_experience, country, city)
    values
      (new.id, v_username, v_display, v_account_type, v_specialty, v_work_kind,
       v_business_kind, v_years, v_country, v_city);
  end;

  insert into public.user_settings (user_id) values (new.id) on conflict do nothing;
  insert into public.streaks (user_id, timezone)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'timezone', ''), 'UTC'))
  on conflict do nothing;
  return new;
end $$;

commit;
