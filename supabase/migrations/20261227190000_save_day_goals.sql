-- The goal the app sets for each study day and the cards finished of it (ADR 0366), stored in
-- `public.study_goals` through a function of its own.
--
-- Additive: it creates two functions, and changes no table and no row. `save_study_goals`, which
-- installed apps call with goals counted from the daily minutes, goes on keeping none of them, so
-- the table holds goals of the one kind.
--
-- Revert, while no client calls it: drop the two functions.

-- Whether save_day_goals keeps a row of [day] sent at [sent_at]: from the day the privacy policy
-- that names these rows takes effect, to the last that has begun in any time zone. UTC+14 is the
-- first zone a day begins in.
create function private.keeps_day_goal(day date, sent_at timestamptz) returns boolean
language sql
stable
set search_path = ''
as $$
  select day between '2027-01-04'
    and (sent_at at time zone 'UTC' + interval '14 hours'
      - make_interval(hours => public.study_day_start_hour()))::date;
$$;

revoke all on function private.keeps_day_goal(date, timestamptz) from public;

-- Stores [goals], objects of `day`, `goal`, `finished`, `met` and `updated_at`, as the caller's, and
-- answers the days it took. The copies of a day, the stored one and each in the request, become one:
-- the goal is the first given that holds a card, the stored one before those sent and these by the
-- time of their edit; the most finished of any copy, up to that goal; and met once any copy is or
-- they reach it. A day this leaves as it was is not written, so its revision stays and no device pulls it again.
--
-- A day private.keeps_day_goal refuses, such as one from a device whose clock is ahead, is left out
-- of the answer and stops none of the others: a refused request would hold back the rest of a sync.
create function public.save_day_goals(goals jsonb) returns setof date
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
  -- Checked here, since a merge with the stored copy would hide either.
  if exists (
    select from jsonb_to_recordset(save_day_goals.goals)
      as g(day date, goal integer, finished integer, met boolean, updated_at timestamptz)
    where not (g is not null)
  ) then
    raise exception 'a day goal is missing a part' using errcode = '23502';
  end if;
  if exists (
    select from jsonb_to_recordset(save_day_goals.goals) as g(goal integer, finished integer)
    where not (g.goal >= 0 and g.finished between 0 and g.goal)
  ) then
    raise exception 'a day finishes from none to all of its goal' using errcode = '23514';
  end if;
  -- The lock private.set_revision takes, held before the stored copies are read, so a request
  -- running beside this one cannot change them in between.
  perform pg_advisory_xact_lock(hashtextextended(owner::text, 0));
  return query
    with taken as (
      select g.day, g.goal, g.finished, g.met, g.updated_at
      from jsonb_to_recordset(save_day_goals.goals)
        as g(day date, goal integer, finished integer, met boolean, updated_at timestamptz)
      where private.keeps_day_goal(g.day, now())
    ),
    copies as (
      select t.*, false as stored from taken as t
      union all
      select s.day, s.goal, s.finished, s.met, s.updated_at, true
      from public.study_goals as s
      where s.user_id = owner and s.day in (select t.day from taken as t)
    ),
    merged as (
      select c.day,
        (array_agg(c.goal order by c.goal > 0 desc, c.stored desc, c.updated_at, c.goal desc))[1]
          as goal,
        max(c.finished) as finished, bool_or(c.met) as met, max(c.updated_at) as updated_at
      from copies as c
      group by c.day
    ),
    kept as (
      select m.day, m.goal, least(m.finished, m.goal) as finished,
        m.met or (m.goal > 0 and m.finished >= m.goal) as met, m.updated_at
      from merged as m
    ),
    written as (
      insert into public.study_goals as s (user_id, day, goal, finished, met, updated_at)
      select owner, k.day, k.goal, k.finished, k.met, k.updated_at from kept as k
      on conflict (user_id, day) do update
        set goal = excluded.goal, finished = excluded.finished, met = excluded.met,
          updated_at = excluded.updated_at
        where (s.goal, s.finished, s.met)
          is distinct from (excluded.goal, excluded.finished, excluded.met)
    )
    select k.day from kept as k order by k.day;
end;
$$;

revoke all on function public.save_day_goals(jsonb) from public, anon;
grant execute on function public.save_day_goals(jsonb) to authenticated;
