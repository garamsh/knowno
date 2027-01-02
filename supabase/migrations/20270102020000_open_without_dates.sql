-- What waited for a date opens now (ADR 0388): exam mode and the daily study time to every signed-in
-- account, card reports from 2027-01-02 00:00 in Korea, and the study days' goals from the study
-- day of 2027-01-03, so that a day already met with one answer stays met.
--
-- It replaces the bodies of two functions, whose grants stay, and moves one setting and its default.
-- It changes no row of a user's. private.exam_mode_early stays.
--
-- Revert, in this order:
-- create or replace `public.exam_mode_open()` as in `20270102010000_open_exam_mode_from_0104.sql`;
-- create or replace `private.keeps_day_goal` as in `20261227190000_save_day_goals.sql`;
-- set `private.triage_settings.card_reports_from` and its default to '2027-01-04 00:00+09'.
-- A goal already stored for 2027-01-03 stays.

create or replace function public.exam_mode_open() returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null;
$$;

create or replace function private.keeps_day_goal(day date, sent_at timestamptz) returns boolean
language sql
stable
set search_path = ''
as $$
  select day between '2027-01-03'
    and (sent_at at time zone 'UTC' + interval '14 hours'
      - make_interval(hours => public.study_day_start_hour()))::date;
$$;

alter table private.triage_settings
  alter column card_reports_from set default '2027-01-02 00:00+09';
update private.triage_settings set card_reports_from = '2027-01-02 00:00+09';
