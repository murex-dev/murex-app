-- 09 - the country is detected, not chosen
--
-- Muse: Abdo's point is that a country the client can type is a country the
-- client can fake, and a marketplace whose locations are fiction is worth
-- nothing. So the country comes from the request itself (the country code the
-- edge network attaches to every call) and the profile row keeps that value.
--
-- The app still shows a country field, but as a locked row: it reads the same
-- detection through detected_country() only so it can display the name. Hiding
-- a picker in the app is not the fix; the trigger below is, because it holds
-- for any client, including a hand-made REST call with the anon key.
--
-- The governorate is chosen by the person, from the detected country's list,
-- and stored in the existing profiles.city column. Nothing here changes that
-- column's meaning; the app now calls it المحافظة.

begin;

-- the country code the edge attached to this request, or null
create or replace function public.detected_country()
returns text language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_headers json;
  v_code text;
begin
  begin
    v_headers := current_setting('request.headers', true)::json;
  exception when others then
    v_headers := null;
  end;
  if v_headers is null then
    return null;
  end if;
  v_code := upper(btrim(coalesce(
    v_headers ->> 'cf-ipcountry',
    v_headers ->> 'x-country-code',
    v_headers ->> 'x-vercel-ip-country',
    ''
  )));
  -- XX is the edge network's "unknown" and T1 is Tor: neither is a country
  if length(v_code) <> 2 or v_code in ('XX', 'T1') then
    return null;
  end if;
  return v_code;
end $$;

-- the app may call it to show the locked value; it changes nothing
grant execute on function public.detected_country() to anon, authenticated;

create or replace function public.lock_profile_country()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_detected text := public.detected_country();
begin
  if v_detected is not null then
    -- detection wins over whatever the client sent, on insert and on update
    new.country := v_detected;
  elsif tg_op = 'UPDATE' and new.country is distinct from old.country then
    -- no detection on this request: the stored country stands, so a later
    -- update cannot quietly move the person to another country
    new.country := old.country;
  end if;
  return new;
end $$;

drop trigger if exists profiles_country_lock on public.profiles;
create trigger profiles_country_lock
  before insert or update on public.profiles
  for each row execute function public.lock_profile_country();

comment on column public.profiles.country is
  'ISO 3166-1 alpha-2 written by profiles_country_lock from the request country; the client cannot set it';
comment on column public.profiles.city is
  'governorate / first-level area inside profiles.country; typed by the person when the app has no list for that country';

commit;
