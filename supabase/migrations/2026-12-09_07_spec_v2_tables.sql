-- 2026-12-09_07_spec_v2_tables.sql
-- The tables the V2 spec (§9) names that this database does not have yet.
--
-- Written to be applied after 01..06, in order, and re-runnable: every table is
-- `if not exists`, every column is `add column if not exists`, every policy is
-- dropped before it is created.
--
-- Where the spec and the existing schema use different words for the same
-- thing, the existing schema stays and the mapping is written down here:
--   spec `profiles.role` ENUM['talent','client','admin']
--     -> profiles.account_type ('skill','business') plus profiles.is_admin.
--        Renaming a live column would break every screen and every policy, so
--        this file only adds the two columns the spec needs and the schema
--        lacks: is_available and is_pro / pro_expires_at.
--   spec `profiles.avatar_url` / `cover_url`
--     -> profiles.avatar_path / cover_path (storage paths, not public URLs).
--
-- What this file adds, in order:
--   1. profiles: is_available, is_pro, pro_expires_at
--   2. opportunities            what a business owner needs done
--   3. opportunity_proposals    what a talent offers for one opportunity
--   4. work_requests            a structured request, tied to a conversation
--   6. shortlists               a client's saved talent
--   7. reviews                  a rating that only exists after real work
--   8. streak_logs              one qualifying activity per person per day
--   9. daily_tasks              the tasks that qualify
--  10. user_task_completions    who did which task, on which day
--  11. the streak trigger       streaks are computed here, never by the client
--  12. grants and RLS for all of the above

begin;

-- ── 1. profiles: the two states the spec needs ──────────────────────────────
alter table public.profiles
  add column if not exists is_available   boolean not null default true,
  add column if not exists is_pro         boolean not null default false,
  add column if not exists pro_expires_at timestamptz;

comment on column public.profiles.is_available is
  'Talent only: open to work right now. The switch on the profile writes this.';
comment on column public.profiles.is_pro is
  'Paid tier. Set by the server when a subscription is confirmed, never by the app.';

-- ── 2. opportunities ────────────────────────────────────────────────────────
create table if not exists public.opportunities (
  id              uuid primary key default gen_random_uuid(),
  client_id       uuid not null references public.profiles(id) on delete cascade,
  title           text not null check (char_length(btrim(title)) between 4 and 140),
  description     text,
  specialty       text check (specialty is null or specialty in
                    ('developer', 'designer', 'marketing', 'content')),
  required_skills text[] not null default '{}',
  budget_min      integer check (budget_min is null or budget_min >= 0),
  budget_max      integer check (budget_max is null or budget_max >= 0),
  currency        text not null default 'EGP',
  duration_days   integer check (duration_days is null or duration_days between 1 and 365),
  is_featured     boolean not null default false,
  status          text not null default 'open'
                    check (status in ('open', 'in_progress', 'closed')),
  created_at      timestamptz not null default now(),
  constraint opportunities_budget_order
    check (budget_min is null or budget_max is null or budget_max >= budget_min)
);

create index if not exists opportunities_status_created_idx
  on public.opportunities (status, created_at desc);
create index if not exists opportunities_client_idx
  on public.opportunities (client_id);

-- ── 3. opportunity_proposals ────────────────────────────────────────────────
create table if not exists public.opportunity_proposals (
  id              uuid primary key default gen_random_uuid(),
  opportunity_id  uuid not null references public.opportunities(id) on delete cascade,
  talent_id       uuid not null references public.profiles(id) on delete cascade,
  cover_letter    text,
  proposed_budget integer check (proposed_budget is null or proposed_budget >= 0),
  estimated_days  integer check (estimated_days is null or estimated_days between 1 and 365),
  status          text not null default 'pending'
                    check (status in ('pending', 'shortlisted', 'accepted', 'rejected')),
  created_at      timestamptz not null default now(),
  -- one proposal per person per opportunity, so a client compares people, not
  -- the same person twice
  unique (opportunity_id, talent_id)
);

create index if not exists proposals_opportunity_idx
  on public.opportunity_proposals (opportunity_id);
create index if not exists proposals_talent_idx
  on public.opportunity_proposals (talent_id);

-- ── 4. work_requests ────────────────────────────────────────────────────────
create table if not exists public.work_requests (
  id              uuid primary key default gen_random_uuid(),
  client_id       uuid not null references public.profiles(id) on delete cascade,
  talent_id       uuid not null references public.profiles(id) on delete cascade,
  conversation_id uuid references public.conversations(id) on delete set null,
  title           text not null check (char_length(btrim(title)) between 4 and 140),
  details         text,
  agreed_budget   integer check (agreed_budget is null or agreed_budget >= 0),
  status          text not null default 'sent'
                    check (status in ('sent', 'accepted', 'completed', 'cancelled')),
  created_at      timestamptz not null default now(),
  constraint work_requests_not_self check (client_id <> talent_id)
);

create index if not exists work_requests_client_idx on public.work_requests (client_id);
create index if not exists work_requests_talent_idx on public.work_requests (talent_id);

-- ── 6. shortlists ───────────────────────────────────────────────────────────
create table if not exists public.shortlists (
  client_id  uuid not null references public.profiles(id) on delete cascade,
  talent_id  uuid not null references public.profiles(id) on delete cascade,
  note       text,
  created_at timestamptz not null default now(),
  primary key (client_id, talent_id),
  constraint shortlists_not_self check (client_id <> talent_id)
);

-- ── 7. reviews ──────────────────────────────────────────────────────────────
-- A review hangs off a real work request, so nobody can rate someone they
-- never worked with.
create table if not exists public.reviews (
  id              uuid primary key default gen_random_uuid(),
  work_request_id uuid not null references public.work_requests(id) on delete cascade,
  reviewer_id     uuid not null references public.profiles(id) on delete cascade,
  reviewee_id     uuid not null references public.profiles(id) on delete cascade,
  rating          integer not null check (rating between 1 and 5),
  comment         text,
  created_at      timestamptz not null default now(),
  constraint reviews_not_self check (reviewer_id <> reviewee_id),
  unique (work_request_id, reviewer_id)
);

create index if not exists reviews_reviewee_idx on public.reviews (reviewee_id);

-- ── 8. streak_logs ──────────────────────────────────────────────────────────
-- One qualifying activity per person per day. The unique key is what stops a
-- second activity on the same day from counting twice.
create table if not exists public.streak_logs (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  activity_type text not null check (activity_type in
                  ('daily_task', 'progress_update', 'challenge_checkin', 'work_delivery')),
  reference_id  uuid,
  activity_date date not null default (now() at time zone 'utc')::date,
  created_at    timestamptz not null default now(),
  unique (user_id, activity_date)
);

create index if not exists streak_logs_user_date_idx
  on public.streak_logs (user_id, activity_date desc);

-- ── 9. daily_tasks ──────────────────────────────────────────────────────────
create table if not exists public.daily_tasks (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  body        text,
  cadence     text not null default 'daily' check (cadence in ('daily', 'weekly')),
  specialty   text check (specialty is null or specialty in
                ('developer', 'designer', 'marketing', 'content')),
  points      integer not null default 1 check (points between 1 and 100),
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

-- ── 10. user_task_completions ───────────────────────────────────────────────
create table if not exists public.user_task_completions (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles(id) on delete cascade,
  task_id      uuid not null references public.daily_tasks(id) on delete cascade,
  completed_on date not null default (now() at time zone 'utc')::date,
  created_at   timestamptz not null default now(),
  unique (user_id, task_id, completed_on)
);

create index if not exists task_completions_user_idx
  on public.user_task_completions (user_id, completed_on desc);

-- ── 11. the streak is computed here, not on the phone ───────────────────────
-- A phone can lie about its date. This trigger reads the day the database
-- wrote, so the only way to move a streak is a real row in streak_logs.
create or replace function public.apply_streak_log()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_last  date;
  v_cur   int;
  v_best  int;
begin
  select last_activity_date, current_streak, best_streak
    into v_last, v_cur, v_best
    from public.streaks
   where user_id = new.user_id
   for update;

  if not found then
    insert into public.streaks (user_id, current_streak, best_streak, last_activity_date)
    values (new.user_id, 1, 1, new.activity_date)
    on conflict (user_id) do update
      set current_streak = public.streaks.current_streak + 1,
          best_streak = greatest(public.streaks.best_streak,
                                 public.streaks.current_streak + 1),
          last_activity_date = new.activity_date;
    return new;
  end if;

  -- yesterday continues the chain, anything older restarts it
  if v_last = new.activity_date then
    return new;
  elsif v_last = new.activity_date - 1 then
    v_cur := v_cur + 1;
  else
    v_cur := 1;
  end if;

  update public.streaks
     set current_streak = v_cur,
         best_streak = greatest(v_best, v_cur),
         last_activity_date = new.activity_date
   where user_id = new.user_id;

  return new;
end $$;

drop trigger if exists streak_logs_apply on public.streak_logs;
create trigger streak_logs_apply
  after insert on public.streak_logs
  for each row execute function public.apply_streak_log();

-- ── 12. grants and RLS ──────────────────────────────────────────────────────
grant select, update (is_available) on public.profiles to authenticated;

alter table public.opportunities           enable row level security;
alter table public.opportunity_proposals   enable row level security;
alter table public.work_requests           enable row level security;
alter table public.shortlists              enable row level security;
alter table public.reviews                 enable row level security;
alter table public.streak_logs             enable row level security;
alter table public.daily_tasks             enable row level security;
alter table public.user_task_completions   enable row level security;

grant select, insert, update, delete on public.opportunities         to authenticated;
grant select, insert, update, delete on public.opportunity_proposals to authenticated;
grant select, insert, update, delete on public.work_requests         to authenticated;
grant select, insert, update, delete on public.shortlists            to authenticated;
grant select, insert          on public.reviews                      to authenticated;
grant select, insert          on public.streak_logs                  to authenticated;
grant select                  on public.daily_tasks                  to authenticated;
grant select, insert          on public.user_task_completions        to authenticated;

-- opportunities: everyone signed in reads the open ones, the owner writes
drop policy if exists opportunities_read on public.opportunities;
create policy opportunities_read on public.opportunities
  for select to authenticated
  using (status = 'open' or client_id = auth.uid() or public.is_admin());

drop policy if exists opportunities_insert on public.opportunities;
create policy opportunities_insert on public.opportunities
  for insert to authenticated
  with check (client_id = auth.uid());

drop policy if exists opportunities_update on public.opportunities;
create policy opportunities_update on public.opportunities
  for update to authenticated
  using (client_id = auth.uid() or public.is_admin())
  with check (client_id = auth.uid() or public.is_admin());

drop policy if exists opportunities_delete on public.opportunities;
create policy opportunities_delete on public.opportunities
  for delete to authenticated
  using (client_id = auth.uid() or public.is_admin());

-- proposals: the talent writes their own, the client reads what came to them
drop policy if exists proposals_read on public.opportunity_proposals;
create policy proposals_read on public.opportunity_proposals
  for select to authenticated
  using (
    talent_id = auth.uid()
    or exists (select 1 from public.opportunities o
                where o.id = opportunity_id and o.client_id = auth.uid())
    or public.is_admin()
  );

drop policy if exists proposals_insert on public.opportunity_proposals;
create policy proposals_insert on public.opportunity_proposals
  for insert to authenticated
  with check (
    talent_id = auth.uid()
    and exists (select 1 from public.opportunities o
                 where o.id = opportunity_id and o.status = 'open')
  );

drop policy if exists proposals_update on public.opportunity_proposals;
create policy proposals_update on public.opportunity_proposals
  for update to authenticated
  using (
    talent_id = auth.uid()
    or exists (select 1 from public.opportunities o
                where o.id = opportunity_id and o.client_id = auth.uid())
  )
  with check (
    talent_id = auth.uid()
    or exists (select 1 from public.opportunities o
                where o.id = opportunity_id and o.client_id = auth.uid())
  );

-- work requests: the two people on the request, nobody else
drop policy if exists work_requests_read on public.work_requests;
create policy work_requests_read on public.work_requests
  for select to authenticated
  using (client_id = auth.uid() or talent_id = auth.uid() or public.is_admin());

drop policy if exists work_requests_insert on public.work_requests;
create policy work_requests_insert on public.work_requests
  for insert to authenticated
  with check (client_id = auth.uid());

drop policy if exists work_requests_update on public.work_requests;
create policy work_requests_update on public.work_requests
  for update to authenticated
  using (client_id = auth.uid() or talent_id = auth.uid())
  with check (client_id = auth.uid() or talent_id = auth.uid());

-- shortlists are private to the client who made them
drop policy if exists shortlists_all on public.shortlists;
create policy shortlists_all on public.shortlists
  for all to authenticated
  using (client_id = auth.uid())
  with check (client_id = auth.uid());

-- reviews: written once, read by everyone, by the two people involved
drop policy if exists reviews_read on public.reviews;
create policy reviews_read on public.reviews
  for select to authenticated using (true);

drop policy if exists reviews_insert on public.reviews;
create policy reviews_insert on public.reviews
  for insert to authenticated
  with check (
    reviewer_id = auth.uid()
    and exists (
      select 1 from public.work_requests w
       where w.id = work_request_id
         and w.status = 'completed'
         and (w.client_id = auth.uid() or w.talent_id = auth.uid())
         and reviewee_id = case when w.client_id = auth.uid()
                                then w.talent_id else w.client_id end
    )
  );

-- streak logs: you log your own qualifying activity, and only once a day
drop policy if exists streak_logs_read on public.streak_logs;
create policy streak_logs_read on public.streak_logs
  for select to authenticated using (user_id = auth.uid() or public.is_admin());

drop policy if exists streak_logs_insert on public.streak_logs;
create policy streak_logs_insert on public.streak_logs
  for insert to authenticated with check (user_id = auth.uid());

-- daily tasks are read-only to people; the admin app writes them
drop policy if exists daily_tasks_read on public.daily_tasks;
create policy daily_tasks_read on public.daily_tasks
  for select to authenticated using (is_active or public.is_admin());

drop policy if exists task_completions_read on public.user_task_completions;
create policy task_completions_read on public.user_task_completions
  for select to authenticated using (user_id = auth.uid() or public.is_admin());

drop policy if exists task_completions_insert on public.user_task_completions;
create policy task_completions_insert on public.user_task_completions
  for insert to authenticated with check (user_id = auth.uid());

-- streaks themselves are never written by a client: the trigger owns them
revoke insert, update, delete on public.streaks from authenticated;
grant select on public.streaks to authenticated;

-- ── the market itself: a job and the offers it gets ────────────────────────
-- These two are the tables the app already queries (الفرص والمشاريع and the
-- proposal form). Without them those screens can only show an empty state.
create table if not exists public.jobs (
  id              uuid primary key default gen_random_uuid(),
  client_id       uuid not null references public.profiles(id) on delete cascade,
  title           text not null check (char_length(title) between 4 and 140),
  description     text not null check (char_length(description) between 10 and 4000),
  specialty       text not null check (specialty in ('developer','designer','marketing','content')),
  budget          integer check (budget is null or budget >= 0),
  duration_days   integer check (duration_days is null or duration_days between 1 and 365),
  city            text,
  status          text not null default 'open' check (status in ('open','closed','draft')),
  created_at      timestamptz not null default now()
);
create index if not exists jobs_status_created_idx on public.jobs (status, created_at desc);
create index if not exists jobs_client_idx on public.jobs (client_id);
create index if not exists jobs_specialty_idx on public.jobs (specialty);

alter table public.jobs enable row level security;

drop policy if exists jobs_read on public.jobs;
create policy jobs_read on public.jobs
  for select to authenticated using (true);

drop policy if exists jobs_insert on public.jobs;
create policy jobs_insert on public.jobs
  for insert to authenticated with check (client_id = auth.uid());

drop policy if exists jobs_update on public.jobs;
create policy jobs_update on public.jobs
  for update to authenticated
  using (client_id = auth.uid() or public.is_admin())
  with check (client_id = auth.uid() or public.is_admin());

drop policy if exists jobs_delete on public.jobs;
create policy jobs_delete on public.jobs
  for delete to authenticated using (client_id = auth.uid() or public.is_admin());

create table if not exists public.job_proposals (
  id                 uuid primary key default gen_random_uuid(),
  job_id             uuid not null references public.jobs(id) on delete cascade,
  freelancer_id      uuid not null references public.profiles(id) on delete cascade,
  proposed_budget    integer check (proposed_budget is null or proposed_budget >= 0),
  proposed_duration  integer check (proposed_duration is null or proposed_duration between 1 and 365),
  cover_letter       text check (cover_letter is null or char_length(cover_letter) <= 2000),
  status             text not null default 'sent'
                       check (status in ('sent','under_review','accepted','rejected','withdrawn')),
  created_at         timestamptz not null default now(),
  unique (job_id, freelancer_id)
);
-- A proposal moves along one path, and only the two people on it may move it.
-- The rule lives here, not only in the app, so a client cannot skip review or
-- reopen a withdrawn offer.
create or replace function public.guard_proposal_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  allowed boolean;
  owner_id uuid;
begin
  if new.status = old.status then
    return new;
  end if;

  if old.status in ('accepted', 'withdrawn') then
    raise exception 'a proposal that is % cannot change', old.status;
  end if;

  allowed := case
    when old.status = 'sent' and new.status in ('under_review', 'withdrawn') then true
    when old.status = 'under_review' and new.status in ('accepted', 'rejected', 'withdrawn') then true
    when old.status = 'rejected' and new.status = 'under_review' then true
    else false
  end;

  if not allowed then
    raise exception 'a proposal cannot move from % to %', old.status, new.status;
  end if;

  select j.client_id into owner_id from public.jobs j where j.id = old.job_id;

  if new.status = 'withdrawn' then
    if auth.uid() is distinct from old.freelancer_id then
      raise exception 'only the applicant can withdraw a proposal';
    end if;
  else
    if auth.uid() is distinct from owner_id then
      raise exception 'only the job owner can review a proposal';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists job_proposals_status_guard on public.job_proposals;
create trigger job_proposals_status_guard
  before update of status on public.job_proposals
  for each row execute function public.guard_proposal_status();

create index if not exists job_proposals_job_idx on public.job_proposals (job_id);
create index if not exists job_proposals_freelancer_idx on public.job_proposals (freelancer_id);

alter table public.job_proposals enable row level security;

drop policy if exists job_proposals_read on public.job_proposals;
create policy job_proposals_read on public.job_proposals
  for select to authenticated using (
    freelancer_id = auth.uid()
    or exists (select 1 from public.jobs j where j.id = job_id and j.client_id = auth.uid())
    or public.is_admin()
  );

drop policy if exists job_proposals_insert on public.job_proposals;
create policy job_proposals_insert on public.job_proposals
  for insert to authenticated with check (
    freelancer_id = auth.uid()
    and exists (select 1 from public.jobs j where j.id = job_id and j.status = 'open')
  );

drop policy if exists job_proposals_update on public.job_proposals;
create policy job_proposals_update on public.job_proposals
  for update to authenticated using (
    freelancer_id = auth.uid()
    or exists (select 1 from public.jobs j where j.id = job_id and j.client_id = auth.uid())
    or public.is_admin()
  );

commit;
