-- The streak: study_streak_before counts the caller's study days in a row whose goal was met before
-- the day holding before, from 04:00 to 04:00 in the zone named, on the days of
-- supabase/fixtures/study-goals/streak.json, which the phone and the web count too and
-- scripts/test-db.ts hands over as the database setting `knowno.study_streaks`; it reads only the
-- caller's answers and goals and runs as the caller.
begin;

create temp table streaks as
select each.number::int as n, each.item as item,
  ('00000000-0000-4000-9000-' || lpad(each.number::text, 12, '0'))::uuid as who
from jsonb_array_elements(current_setting('knowno.study_streaks')::jsonb)
  with ordinality as each (item, number);

select plan(21 + (select count(*)::int from streaks));

-- One user per case, so each case reads only its own answers.
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'utc@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'late-utc@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'seoul-before@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'seoul-at@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'los-angeles@example.com'),
  ('00000000-0000-4000-8000-000000000006', 'los-angeles-after@example.com'),
  ('00000000-0000-4000-8000-000000000007', 'los-angeles-start@example.com'),
  ('00000000-0000-4000-8000-000000000008', 'los-angeles-before-start@example.com'),
  ('00000000-0000-4000-8000-000000000009', 'other@example.com');

-- Stores an answer of [who] at [at]. Written in replica mode, which
-- skips the foreign keys and the revision trigger, since the streak reads only the answer's time.
create function pg_temp.answer(who uuid, at timestamptz) returns void
language plpgsql as $$
begin
  set local session_replication_role = replica;
  insert into public.reviews
    (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at, revision)
  values (gen_random_uuid(), who, gen_random_uuid(), 'good', at, 1000, at, 0);
  set local session_replication_role = origin;
end;
$$;

-- The streak study_streak_before returns to [who], signed in, for [time_zone] and [before].
create function pg_temp.streak_of(who uuid, time_zone text, before timestamptz) returns integer
language plpgsql as $$
declare
  streak integer;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  set local role authenticated;
  streak := public.study_streak_before(time_zone, before);
  reset role;
  return streak;
end;
$$;

-- With no goal kept, a day with an answer is met: answers at noon UTC on 14, 13 and
-- 10 October 2026 and at 05:00 on the 12th; there the streak is 3 with today, the 14th.
select pg_temp.answer('00000000-0000-4000-8000-000000000001', '2026-10-14 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000001', '2026-10-13 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000001', '2026-10-12 05:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000001', '2026-10-10 12:00Z');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 20:00Z'), 2,
  'the two days before today, the 13th and the 12th, are in a row; the 11th has no answer');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-16 12:00Z'), 0,
  'a gap: the day before the 16th has no answer, so no run reaches it');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-15 12:00Z'), 3,
  'control: from the 15th, the 14th, 13th and 12th are in a row');

-- An answer at 03:00 belongs to the day before.
select pg_temp.answer('00000000-0000-4000-8000-000000000002', '2026-10-14 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000002', '2026-10-14 03:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000002', '2026-10-12 12:00Z');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000002', 'UTC', '2026-10-14 20:00Z'), 2,
  'an answer at 03:00 on the 14th counts for the 13th, so the 13th and the 12th are in a row');

-- A day starts at 04:00 local time: 03:59 and 04:00 on 15 October in Seoul are 18:59 and
-- 19:00 UTC on the 14th. At 11:00 in Seoul on the 15th, today began at 04:00.
select pg_temp.answer('00000000-0000-4000-8000-000000000003', '2026-10-14 18:59Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000004', '2026-10-14 19:00Z');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000003', 'Asia/Seoul', '2026-10-15 02:00Z'), 1,
  'an answer at 03:59 in Seoul counts for the day before');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000004', 'Asia/Seoul', '2026-10-15 02:00Z'), 0,
  'an answer at 04:00 in Seoul counts for today, not before it');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000004', 'Asia/Seoul', '2026-10-15 20:00Z'), 1,
  'control: the same answer counts for the day before 05:00 in Seoul on the 16th');

-- A day runs from 04:00 to 04:00 local time across a change of offset: in Los Angeles
-- the day of 31 October 2026 runs from 11:00 UTC that day (04:00 PDT) to 12:00 UTC on 1 November
-- (04:00 PST), 25 hours. Each case asks at 12:00 PST on 1 November, 20:00 UTC.
select pg_temp.answer('00000000-0000-4000-8000-000000000005', '2026-11-01 11:30Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000006', '2026-11-01 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000007', '2026-10-31 11:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000008', '2026-10-31 10:59Z');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000005', 'America/Los_Angeles', '2026-11-01 20:00Z'),
  1, '03:30 PST on 1 November, past a fixed 24 hours, counts for 31 October');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000006', 'America/Los_Angeles', '2026-11-01 20:00Z'),
  0, '04:00 PST on 1 November counts for that day, today');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000007', 'America/Los_Angeles', '2026-11-01 20:00Z'),
  1, '04:00 PDT on 31 October counts for 31 October');
select is(
  pg_temp.streak_of('00000000-0000-4000-8000-000000000008', 'America/Los_Angeles', '2026-11-01 20:00Z'),
  0, '03:59 PDT on 31 October counts for 30 October, so 31 October has no answer');

-- With no goal kept the function counts as the one before goals were kept, whose body in
-- 20261019230000_drop_review_state_tombstones.sql this is: a user a zone, whose days are
-- answered at 04:00, noon, 23:30 and 03:59:59 the next morning by turns but for each ninth, and who
-- asks four times a day from before the autumn's changes of offset to past the first day a goal is
-- kept.
create function pg_temp.streak_by_answers(time_zone text, before timestamptz)
returns integer
language sql
stable
security invoker
set search_path = ''
as $$
  with recursive days (day_start, streak) as (
    select (date_trunc('day', (streak_by_answers.before at time zone streak_by_answers.time_zone)
        - make_interval(hours => public.study_day_start_hour()))
        + make_interval(hours => public.study_day_start_hour()) - interval '1 day')
        at time zone streak_by_answers.time_zone,
      0
    union all
    select ((d.day_start at time zone streak_by_answers.time_zone) - interval '1 day')
        at time zone streak_by_answers.time_zone,
      d.streak + 1
    from days as d
    where (
      select max(r.reviewed_at) from public.reviews as r
      where r.user_id = (select auth.uid())
        and r.reviewed_at < ((d.day_start at time zone streak_by_answers.time_zone) + interval '1 day')
          at time zone streak_by_answers.time_zone
    ) >= d.day_start
  )
  select max(streak) from days
$$;

create temp table zones as
select n, zone, ('00000000-0000-4000-a000-' || lpad(n::text, 12, '0'))::uuid as who
from unnest(array['UTC', 'Asia/Seoul', 'America/Los_Angeles', 'Asia/Kathmandu', 'Australia/Lord_Howe'])
  with ordinality as each (zone, n);
insert into auth.users (id, email) select who, 'zone-' || n || '@example.com' from zones;
select pg_temp.answer(z.who, (date '2026-09-28' + d
  + (array['04:00', '12:00', '23:30', '27:59:59']::interval[])[1 + d % 4]) at time zone z.zone)
from zones as z, generate_series(0, 115) as d
where d % 9 <> 0;

-- What both functions count for [who], signed in, at each time asked.
create function pg_temp.both_streaks(who uuid, zone text)
returns table (at timestamptz, by_goal integer, by_answers integer)
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  set local role authenticated;
  return query
    select asked.at, public.study_streak_before(zone, asked.at),
      pg_temp.streak_by_answers(zone, asked.at)
    from generate_series(0, 115) as d
    cross join unnest(array['00:30', '03:59:59', '04:00', '20:00']::time[]) as t
    cross join lateral (select (date '2026-09-28' + d + t) at time zone zone as at) as asked;
  reset role;
end;
$$;
create temp table counted as
select z.zone, b.* from zones as z cross join lateral pg_temp.both_streaks(z.who, z.zone) as b;
select is_empty('select * from counted where by_goal is distinct from by_answers',
  'with no goal kept every streak is what it was, in each zone and on each side of 04:00');
select results_eq(
  'select count(distinct zone)::int, min(by_answers), max(by_answers) >= 7 from counted',
  $$values (5, 0, true)$$, 'control: the streaks compared run from none to a week and more');

-- The days whose goal is kept, one user a case, each answered at noon.
insert into auth.users (id, email)
select who, 'streak-' || n || '@example.com' from streaks;
select pg_temp.answer(s.who, (day || ' 12:00Z')::timestamptz)
from streaks as s, jsonb_array_elements_text(s.item->'answered') as day;
insert into public.study_goals (user_id, day, goal, finished, met, updated_at)
select s.who, kept.key::date, (kept.value->>0)::int, (kept.value->>1)::int,
  (kept.value->>2)::boolean, '2027-02-28 00:00Z'
from streaks as s, jsonb_each(s.item->'goals') as kept;
select isnt_empty('select from streaks', 'the fixture holds cases');
select is(pg_temp.streak_of(who, 'UTC', ((item->>'today') || ' 20:00Z')::timestamptz),
  (item->>'before')::int, item->>'name')
from streaks order by n;

-- Only the caller's goals count: user 9 answered none of these days and kept no goal of them.
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000009', 'UTC', '2027-02-10 20:00Z'), 0,
  'another user''s goals do not count');

-- Only the caller's answers count.
select pg_temp.answer('00000000-0000-4000-8000-000000000009', '2026-10-15 13:00Z');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000009', 'UTC', '2026-10-16 12:00Z'), 1,
  'an answer on the day before counts');
select is(pg_temp.streak_of('00000000-0000-4000-8000-000000000009', 'UTC', '2026-10-15 20:00Z'), 0,
  'another user''s answers do not count: user 1''s 14th, 13th and 12th are not this user''s');

select throws_ok(
  $$select pg_temp.streak_of('00000000-0000-4000-8000-000000000001', 'Mars/Olympus', '2026-10-16 12:00Z')$$,
  '22023', null, 'a zone Postgres does not know raises');

select function_privs_are('public', 'study_streak_before', array['text', 'timestamp with time zone'],
  'authenticated', array['EXECUTE'], 'authenticated may read its streak');
select function_privs_are('public', 'study_streak_before', array['text', 'timestamp with time zone'],
  'anon', array[]::text[], 'anon may not');
select results_eq(
  $$select prosecdef, provolatile = 's', proconfig = array['search_path=""'] from pg_proc
    where oid = 'public.study_streak_before(text, timestamptz)'::regprocedure$$,
  $$values (false, true, true)$$,
  'it runs as the caller, is stable, and sets an empty search_path');

select * from finish();
rollback;
