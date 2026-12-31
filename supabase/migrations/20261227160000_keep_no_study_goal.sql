-- No goal counted from the daily minutes is stored (ADR 0368), so a streak goes on counting the days
-- with an answer until the goal the app sets is recorded.
--
-- It replaces the body of one private function, whose signature and privileges stay. It changes no
-- table and no row. An installed app that still sends its days is answered as for a day before the
-- first one kept: save_study_goals leaves each out and refuses nothing.
--
-- Revert: run the `create function private.keeps_study_goal` statement of
-- `20261227076000_study_goals.sql` as `create or replace`.

-- Whether save_study_goals keeps a row of [day] sent at [sent_at]: from the first study day whose
-- goal is kept, one that never comes, to the last that has begun in any time zone. UTC+14 is the
-- first zone a day begins in.
create or replace function private.keeps_study_goal(day date, sent_at timestamptz) returns boolean
language sql
stable
set search_path = ''
as $$
  select day between 'infinity'
    and (sent_at at time zone 'UTC' + interval '14 hours'
      - make_interval(hours => public.study_day_start_hour()))::date;
$$;
