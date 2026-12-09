-- 10 - a specialty list worth the name, and a checked way out of it
--
-- Muse: the four pills the app offered were not a list of jobs, they were a
-- guess. This replaces them with the specialties people are actually hired
-- for, grouped, and adds "تخصص آخر" for anything real that is missing. The
-- typed value is stored in its own column so the curated slug keeps its
-- meaning for search and counts, and it is validated here, not only in the
-- app: length, required only with 'other', and a profanity check.
--
-- Re-runnable: every constraint is dropped first, the functions replaced.

begin;

alter table public.profiles
  add column if not exists specialty_other text;

alter table public.profiles drop constraint if exists profiles_specialty_check;
alter table public.profiles add constraint profiles_specialty_check
  check (specialty is null or specialty in (
    -- development
    'web', 'mobile', 'backend', 'fullstack', 'devops', 'qa', 'security',
    'data', 'ai', 'game',
    -- design
    'uiux', 'graphic', 'motion', 'illustration', 'threed',
    -- content
    'copywriting', 'translation', 'social_content', 'voiceover', 'photo',
    'video_edit',
    -- marketing and sales
    'digital_marketing', 'seo', 'social_media', 'ads', 'sales',
    -- business and management
    'project_management', 'product', 'accounting', 'hr', 'consulting',
    -- the way out of the list
    'other',
    -- rows written before this list existed still validate and still read
    'developer', 'designer', 'marketing', 'content'
  ));

alter table public.profiles drop constraint if exists profiles_specialty_other_len;
alter table public.profiles add constraint profiles_specialty_other_len
  check (specialty_other is null
         or char_length(btrim(specialty_other)) between 2 and 40);

-- the typed value belongs to 'other' and to nothing else, so a profile can
-- never carry a free label that search will not see as a specialty
alter table public.profiles drop constraint if exists profiles_specialty_other_shape;
alter table public.profiles add constraint profiles_specialty_other_shape
  check (
    (specialty = 'other'
      and specialty_other is not null
      and char_length(btrim(specialty_other)) >= 2)
    or (coalesce(specialty, '') <> 'other' and specialty_other is null)
  );

-- Word by word, not substring: "أكسسوارات" must not trip a check for a rude
-- three-letter word that happens to sit inside it. Diacritics, tatweel and the
-- alef/ya/waw variants are folded first so they cannot be used to slip past.
create or replace function public.text_is_clean(p_text text)
returns boolean language plpgsql immutable set search_path = public, pg_temp as $$
declare
  v_norm text := lower(coalesce(p_text, ''));
  v_word text;
  v_banned text[] := array[
    'كس', 'شرموط', 'شرموطة', 'عرص', 'خرا', 'طيز', 'زبر', 'نيك', 'قحب',
    'قحبة', 'لبوة', 'سكسي', 'متناك', 'خول', 'معرص',
    'fuck', 'fucking', 'shit', 'bitch', 'cunt', 'dick', 'pussy', 'whore',
    'slut', 'nigger', 'faggot', 'bastard'
  ];
begin
  v_norm := regexp_replace(v_norm, '[ًٌٍَُِّْـ]', '', 'g');
  v_norm := translate(v_norm, 'أإآ', 'ااا');
  v_norm := translate(v_norm, 'ى', 'ي');
  v_norm := translate(v_norm, 'ؤ', 'و');
  v_norm := translate(v_norm, 'ئ', 'ي');
  foreach v_word in array regexp_split_to_array(v_norm, '[^a-z0-9ء-ي]+') loop
    if v_word = any(v_banned) then
      return false;
    end if;
    -- a banned stem wearing a normal Arabic ending still counts
    if exists (
      select 1 from unnest(v_banned) b
       where char_length(b) > 3 and v_word like b || '%'
    ) then
      return false;
    end if;
  end loop;
  return true;
end $$;

create or replace function public.check_specialty_other()
returns trigger language plpgsql set search_path = public, pg_temp as $$
begin
  if new.specialty_other is not null
     and not public.text_is_clean(new.specialty_other) then
    raise exception 'specialty_other_rejected' using errcode = 'P0001';
  end if;
  return new;
end $$;

drop trigger if exists profiles_specialty_other_clean on public.profiles;
create trigger profiles_specialty_other_clean
  before insert or update on public.profiles
  for each row execute function public.check_specialty_other();

-- sign-up carries the typed specialty in the auth metadata, because the
-- profile row is written by a trigger before the client has a session
create or replace function public.fill_specialty_other()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.specialty_other is null then
    select nullif(btrim(u.raw_user_meta_data ->> 'specialty_other'), '')
      into new.specialty_other
      from auth.users u
     where u.id = new.id;
  end if;
  return new;
end $$;

drop trigger if exists profiles_fill_specialty_other on public.profiles;
create trigger profiles_fill_specialty_other
  before insert on public.profiles
  for each row execute function public.fill_specialty_other();

comment on column public.profiles.specialty_other is
  'the typed specialty when profiles.specialty = other; 2-40 characters, profanity-checked';

commit;
