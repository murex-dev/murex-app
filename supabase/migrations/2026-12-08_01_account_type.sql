-- 01 - account type and city on the profile
--
-- Muse: this is the column the app has been missing. Today a programmer, a
-- designer, a client and a student are the same row, so every card in explore
-- looks identical and the section header promises a distinction the schema
-- cannot store. Nothing in this file has been applied by the app.
--
-- The framing is Abdo's: a person is either a skill owner (they do the work)
-- or a business owner (they need the work done). A skill owner then carries a
-- specialty; a business owner carries the kind of work they have.

begin;

alter table public.profiles
  add column if not exists account_type text not null default 'skill',
  add column if not exists specialty text,
  add column if not exists work_kind text,
  add column if not exists years_experience smallint,
  -- city level only: the app never stores a precise position, and a section
  -- that claims proximity has to have something to claim it from
  add column if not exists city text;

alter table public.profiles drop constraint if exists profiles_account_type_check;
alter table public.profiles add constraint profiles_account_type_check
  check (account_type in ('skill', 'business'));

-- developer, designer, marketing, content
alter table public.profiles drop constraint if exists profiles_specialty_check;
alter table public.profiles add constraint profiles_specialty_check
  check (specialty is null
         or specialty in ('developer', 'designer', 'marketing', 'content'));

-- a company, a small project, or someone hiring
alter table public.profiles drop constraint if exists profiles_work_kind_check;
alter table public.profiles add constraint profiles_work_kind_check
  check (work_kind is null or work_kind in ('company', 'project', 'hiring'));

alter table public.profiles drop constraint if exists profiles_years_experience_check;
alter table public.profiles add constraint profiles_years_experience_check
  check (years_experience is null or years_experience between 0 and 60);

-- The two branches never mix: a skill owner has no work kind, a business owner
-- has no specialty. Existing rows keep the default and stay valid because the
-- constraint does not force either field to be filled yet.
alter table public.profiles drop constraint if exists profiles_account_shape;
alter table public.profiles add constraint profiles_account_shape
  check (
    (account_type = 'skill' and work_kind is null)
    or (account_type = 'business' and specialty is null)
  );

-- Sign-up carries the choice in the auth metadata (the profile row is created
-- by this trigger, before the client has a session), so the trigger copies it
-- across and drops a value that does not belong to the chosen branch.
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
    v_work_kind := null;
    if v_specialty not in ('developer', 'designer', 'marketing', 'content') then
      v_specialty := null;
    end if;
  else
    v_specialty := null;
    if v_work_kind not in ('company', 'project', 'hiring') then
      v_work_kind := null;
    end if;
  end if;
  if v_years is not null and (v_years < 0 or v_years > 60) then
    v_years := null;
  end if;

  begin
    insert into public.profiles
      (id, username, display_name, account_type, specialty, work_kind,
       years_experience, country, city)
    values
      (new.id, v_username, v_display, v_account_type, v_specialty, v_work_kind,
       v_years, v_country, v_city);
  exception when unique_violation then
    -- only a name the user picked can be "taken"; a generated one just retries
    if coalesce(new.raw_user_meta_data ->> 'username', '') <> '' then
      raise exception 'username_taken: this username is already in use' using errcode = 'P0001';
    end if;
    v_username := left(v_base, 16) || '_' || substr(md5(random()::text), 1, 8);
    insert into public.profiles
      (id, username, display_name, account_type, specialty, work_kind,
       years_experience, country, city)
    values
      (new.id, v_username, v_display, v_account_type, v_specialty, v_work_kind,
       v_years, v_country, v_city);
  end;

  insert into public.user_settings (user_id) values (new.id) on conflict do nothing;
  insert into public.streaks (user_id, timezone)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'timezone', ''), 'UTC'))
  on conflict do nothing;
  return new;
end $$;

commit;
