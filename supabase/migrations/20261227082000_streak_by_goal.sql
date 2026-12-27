-- The streak counts the days a goal was met (ADR 0331), in place of the days with an answer.
--
-- Additive: it replaces the body of one function, whose signature, result and privileges stay, so
-- every installed app and the web go on calling it. It changes no row. While no row of
-- `study_goals` is stored it returns what it did.
--
-- Revert: run the `create or replace function public.study_streak_before` statement of
-- `20261019230000_drop_review_state_tombstones.sql`.

-- How many study days in a row before the one holding [before], from 04:00 to 04:00 in
-- [time_zone], the caller met the goal of. A day counts as `public.study_goals` keeps it: met, or
-- else ending the row, but one that held no card, which is passed over. A day with no row, or one
-- a device took for empty, is met with an answer in it.
create or replace function public.study_streak_before(time_zone text, before timestamptz)
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  with recursive days (day, streak) as (
    select ((study_streak_before.before at time zone study_streak_before.time_zone)
        - make_interval(hours => public.study_day_start_hour()))::date,
      0
    union all
    select past.day, d.streak + (state.met)::integer
    from days as d
    cross join lateral (select d.day - 1 as day) as past
    left join public.study_goals as g
      on g.user_id = (select auth.uid()) and g.day = past.day
    cross join lateral (
      select coalesce(g.met, false) or (coalesce(g.goal, 0) = 0 and exists (
        select from public.reviews as r
        where r.user_id = (select auth.uid())
          and r.reviewed_at >= (past.day + make_interval(hours => public.study_day_start_hour()))
            at time zone study_streak_before.time_zone
          and r.reviewed_at < (past.day + 1 + make_interval(hours => public.study_day_start_hour()))
            at time zone study_streak_before.time_zone
      )) as met
    ) as state
    where state.met or g.goal = 0
  )
  select max(streak) from days
$$;
