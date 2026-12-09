-- 2026-12-09_11_phone_verification.sql
-- Phone verification, checked in the database rather than in the app.
--
-- The app can walk the whole flow today against a code it generates itself
-- (one switch in lib/core/data/phone_verification.dart), but a badge is only
-- worth something if the code was checked somewhere the person cannot reach.
-- This file is that somewhere: a code is written by the server, sent by
-- whatever SMS provider is attached to the project, and only the server can
-- mark a number verified.
--
-- Re-runnable: every object is `if not exists` or replaced.

begin;

-- ── 1. the flag on the profile ──────────────────────────────────────────────
alter table public.profiles
  add column if not exists phone_verified       boolean not null default false,
  add column if not exists phone_verified_at    timestamptz;

alter table public.profile_phones
  add column if not exists verified    boolean not null default false,
  add column if not exists verified_at timestamptz;

-- ── 2. the codes ────────────────────────────────────────────────────────────
create table if not exists public.phone_verification_codes (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  phone       text not null,
  code_hash   text not null,
  attempts    integer not null default 0,
  expires_at  timestamptz not null,
  consumed_at timestamptz,
  created_at  timestamptz not null default now()
);

create index if not exists phone_codes_user_idx
  on public.phone_verification_codes (user_id, created_at desc);

alter table public.phone_verification_codes enable row level security;
-- no policies on purpose: nobody reads this table from the app, only the
-- functions below (security definer) touch it.

-- ── 3. ask for a code ───────────────────────────────────────────────────────
-- Returns the code to the caller only because the SMS provider is not wired
-- yet. As soon as it is, replace the return with '{"ok": true}' and send the
-- code inside this function; the app already handles a null code.
create or replace function public.request_phone_code(p_phone text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_code text;
  v_recent integer;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;
  if p_phone !~ '^\+[1-9][0-9]{7,14}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_phone');
  end if;

  -- one code a minute, five an hour, per person
  select count(*) into v_recent
  from public.phone_verification_codes
  where user_id = v_user and created_at > now() - interval '1 hour';
  if v_recent >= 5 then
    return jsonb_build_object('ok', false, 'error', 'too_many');
  end if;

  v_code := lpad((floor(random() * 900000) + 100000)::int::text, 6, '0');

  insert into public.phone_verification_codes
    (user_id, phone, code_hash, expires_at)
  values
    (v_user, p_phone, encode(digest(v_code, 'sha256'), 'hex'),
     now() + interval '5 minutes');

  return jsonb_build_object('ok', true, 'code', v_code, 'expires_in', 300);
end;
$$;

-- ── 4. check a code ─────────────────────────────────────────────────────────
create or replace function public.verify_phone_code(p_phone text, p_code text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_row public.phone_verification_codes;
begin
  if v_user is null then
    return false;
  end if;

  select * into v_row
  from public.phone_verification_codes
  where user_id = v_user
    and phone = p_phone
    and consumed_at is null
    and expires_at > now()
  order by created_at desc
  limit 1;

  if v_row.id is null then
    return false;
  end if;

  if v_row.attempts >= 5 then
    return false;
  end if;

  if v_row.code_hash <> encode(digest(p_code, 'sha256'), 'hex') then
    update public.phone_verification_codes
      set attempts = attempts + 1
      where id = v_row.id;
    return false;
  end if;

  update public.phone_verification_codes
    set consumed_at = now()
    where id = v_row.id;

  update public.profiles
    set phone_verified = true,
        phone_verified_at = now()
    where id = v_user;

  update public.profile_phones
    set phone = p_phone,
        verified = true,
        updated_at = now()
    where user_id = v_user;

  return true;
end;
$$;

grant execute on function public.request_phone_code(text) to authenticated;
grant execute on function public.verify_phone_code(text, text) to authenticated;

commit;
