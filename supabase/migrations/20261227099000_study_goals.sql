-- What each study day asked of a user and how much of it they finished (ADR 0331,
-- `server-study.md` §Study goals), synced between the phone and the web.
--
-- Additive: it creates one table and two functions, and changes no row. A day without a row is
-- counted from its answers, as every day until now.
--
-- Revert, while no client writes it: drop the two functions and the table.

-- One study day of a user: how many cards its plan held, how many of them were finished, and
-- whether the plan was finished at any time in it. A day with a goal of 0 not [met] held no card.
create table public.study_goals (
  user_id uuid not null references auth.users on delete cascade,
  -- The day's date where the user was, from 04:00 to 04:00.
  day date not null,
  goal integer not null check (goal >= 0),
  finished integer not null check (finished between 0 and goal),
  met boolean not null,
  updated_at timestamptz not null,
  revision bigint not null,
  primary key (user_id, day)
);

create index study_goals_user_id_revision on public.study_goals (user_id, revision);

create trigger set_revision before insert or update on public.study_goals
  for each row execute function private.set_revision();

alter table public.study_goals enable row level security;

-- A user reads its own rows; writes go through save_study_goals alone, which merges two devices'.
revoke all on public.study_goals from anon, authenticated;
grant select on public.study_goals to authenticated;
create policy study_goals_select on public.study_goals for select to authenticated
  using ((select auth.uid()) = user_id);

-- Whether save_study_goals keeps a row of [day] sent at [sent_at]: from the first study day whose
-- goal is kept, the day the privacy policy that names these rows takes effect, to the last that has
-- begun in any time zone. UTC+14 is the first zone a day begins in.
create function private.keeps_study_goal(day date, sent_at timestamptz) returns boolean
language sql
stable
set search_path = ''
as $$
  select day between '2027-01-04'
    and (sent_at at time zone 'UTC' + interval '14 hours'
      - make_interval(hours => public.study_day_start_hour()))::date;
$$;

revoke all on function private.keeps_study_goal(date, timestamptz) from public;

-- Stores [goals], objects of `day`, `goal`, `finished`, `met` and `updated_at`, as the caller's, and
-- answers the days it took. The copies of a day, the stored one and each in the request, become one:
-- it is met once any copy is; the counts are the latest edit's, or of edits at one time, those with
-- more finished, then the larger goal; but a day that held no card never takes the place of one that
-- did. A day this leaves as it was is not written, so its revision stays
-- and no device pulls it again.
--
-- A day private.keeps_study_goal refuses, such as one from a device whose clock is ahead, is left
-- out of the answer and stops none of the others: a refused request would hold back the rest of a
-- sync.
create function public.save_study_goals(goals jsonb) returns setof date
language plpgsql
security definer
set search_path = ''
as $$
declare
  owner constant uuid := auth.uid();
begin
  if owner is null then
    raise exception 'a signed-in user is required' using errcode = '42501';
  end if;
  if (select public.is_suspended()) then
    raise exception 'the account is suspended' using errcode = '42501';
  end if;
  -- Checked here, since a merge with the stored copy would hide it.
  if exists (
    select from jsonb_to_recordset(save_study_goals.goals)
      as g(day date, goal integer, finished integer, met boolean, updated_at timestamptz)
    where not (g is not null)
  ) then
    raise exception 'a study goal is missing a part' using errcode = '23502';
  end if;
  -- The lock private.set_revision takes, held before the stored copies are read, so a request
  -- running beside this one cannot change them in between.
  perform pg_advisory_xact_lock(hashtextextended(owner::text, 0));
  return query
    with taken as (
      select g.day, g.goal, g.finished, g.met, g.updated_at
      from jsonb_to_recordset(save_study_goals.goals)
        as g(day date, goal integer, finished integer, met boolean, updated_at timestamptz)
      where private.keeps_study_goal(g.day, now())
    ),
    copies as (
      select t.* from taken as t
      union all
      select s.day, s.goal, s.finished, s.met, s.updated_at
      from public.study_goals as s
      where s.user_id = owner and s.day in (select t.day from taken as t)
    ),
    merged as (
      select distinct on (c.day) c.day, c.goal, c.finished,
        bool_or(c.met) over (partition by c.day) as met, c.updated_at
      from copies as c
      order by c.day, (c.goal > 0 or c.met) desc, c.updated_at desc,
        c.finished desc, c.goal desc
    ),
    written as (
      insert into public.study_goals as s (user_id, day, goal, finished, met, updated_at)
      select owner, m.day, m.goal, m.finished, m.met, m.updated_at from merged as m
      on conflict (user_id, day) do update
        set goal = excluded.goal, finished = excluded.finished, met = excluded.met,
          updated_at = excluded.updated_at
        where (s.goal, s.finished, s.met, s.updated_at)
          is distinct from (excluded.goal, excluded.finished, excluded.met, excluded.updated_at)
    )
    select m.day from merged as m order by m.day;
end;
$$;

revoke all on function public.save_study_goals(jsonb) from public, anon;
grant execute on function public.save_study_goals(jsonb) to authenticated;
