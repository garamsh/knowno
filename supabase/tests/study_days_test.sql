-- The study days: study_days_before returns the caller's latest study days before a time, from
-- 04:00 to 04:00 in the zone named, each with its reviews', first answers' and review cards' time
-- and number, every answer counted up to the cap, and its new and review cards missed first; it
-- reads only the caller's live answers and runs as the caller.
begin;
select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-000000000001', 'window@example.com'),
  ('00000000-0000-4000-8000-000000000002', 'longer@example.com'),
  ('00000000-0000-4000-8000-000000000003', 'seoul@example.com'),
  ('00000000-0000-4000-8000-000000000004', 'first@example.com'),
  ('00000000-0000-4000-8000-000000000005', 'missed@example.com');

-- The id of the card named by the letter [name].
create function pg_temp.card(name char) returns uuid
language sql as $$
  select (repeat(name, 8) || '-0000-4000-8000-000000000000')::uuid
$$;

-- Stores an answer of [who] to the card named [card] at [at], taking [ms]. Written in replica
-- mode, which skips the foreign keys and the revision trigger, since the function reads
-- only the answer's card, rating, time and duration.
create function pg_temp.answer(
  who uuid, card char, at timestamptz, ms integer default 6000, rating text default 'good'
) returns void
language plpgsql as $$
begin
  set local session_replication_role = replica;
  insert into public.reviews
    (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at, revision)
  values (gen_random_uuid(), who, pg_temp.card(card), rating, at, ms, at, 0);
  set local session_replication_role = origin;
end;
$$;

-- What study_days_before returns to [who], signed in, as one text per day, oldest first.
create function pg_temp.days_of(
  who uuid, time_zone text, before timestamptz, days integer, cap_ms integer default 30000
) returns text[]
language plpgsql as $$
declare
  result text[];
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select array_agg(format('%s %s/%s %s/%s %s/%s', d.day_start, d.review_ms, d.reviews, d.first_ms,
      d.first_answers, d.review_card_ms, d.review_cards) order by d.day_start)
    into result
    from public.study_days_before(time_zone, before, days, cap_ms) as d;
  reset role;
  return result;
end;
$$;

-- The cards missed first, of the new cards and of the review cards, on each of [who]'s study days,
-- as one text per day, oldest first.
create function pg_temp.misses_of(who uuid, before timestamptz) returns text[]
language plpgsql as $$
declare
  result text[];
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select array_agg(format('%s %s/%s %s/%s', d.day_start, d.first_misses, d.first_answers,
      d.review_misses, d.review_cards) order by d.day_start)
    into result
    from public.study_days_before('UTC', before, 30, 30000) as d;
  reset role;
  return result;
end;
$$;

set local timezone = 'UTC';

-- Three study days with rests between, UTC: card a first answered on the 8th and reviewed on the
-- 10th, card b first answered on the 12th; and one answer on the 14th, today.
select pg_temp.answer('00000000-0000-4000-8000-000000000001', 'a', '2026-10-08 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000001', 'a', '2026-10-10 12:00Z', 4000);
select pg_temp.answer('00000000-0000-4000-8000-000000000001', 'b', '2026-10-12 12:00Z', 600000);
select pg_temp.answer('00000000-0000-4000-8000-000000000001', 'b', '2026-10-14 05:00Z');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 04:00Z', 30),
  array['2026-10-08 04:00:00+00 0/0 6000/1 0/0', '2026-10-10 04:00:00+00 4000/1 0/0 4000/1',
    '2026-10-12 04:00:00+00 0/0 30000/1 0/0'],
  'each study day before today, oldest first, rests left out, a review and a first answer apart, a card answered before the day a review card, the 10-minute answer counted as 30 s');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 04:00Z', 2),
  array['2026-10-10 04:00:00+00 4000/1 0/0 4000/1', '2026-10-12 04:00:00+00 0/0 30000/1 0/0'],
  'only the latest so many study days, however many days of rest lie between them');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 04:00Z', 30, 1000000),
  array['2026-10-08 04:00:00+00 0/0 6000/1 0/0', '2026-10-10 04:00:00+00 4000/1 0/0 4000/1',
    '2026-10-12 04:00:00+00 0/0 600000/1 0/0'],
  'control: under a higher cap the stored 10 minutes count whole');

-- The same two latest study days, and longer history before them on another card: the window
-- reads the same.
select pg_temp.answer('00000000-0000-4000-8000-000000000002', 'a', '2026-10-08 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000002', 'a', '2026-10-10 12:00Z', 4000);
select pg_temp.answer('00000000-0000-4000-8000-000000000002', 'b', '2026-10-12 12:00Z', 600000);
select pg_temp.answer('00000000-0000-4000-8000-000000000002', 'c', '2026-09-01 12:00Z', 25000);
select pg_temp.answer('00000000-0000-4000-8000-000000000002', 'c', '2026-09-02 12:00Z', 25000);
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000002', 'UTC', '2026-10-14 04:00Z', 2),
  pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 04:00Z', 2),
  'history before the window changes nothing in it');
select isnt(
  pg_temp.days_of('00000000-0000-4000-8000-000000000002', 'UTC', '2026-10-14 04:00Z', 30),
  pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'UTC', '2026-10-14 04:00Z', 30),
  'control: a window long enough to reach it reads it');

-- 03:59 and 04:00 on 15 October in Seoul are 18:59 and 19:00 UTC on the 14th.
select pg_temp.answer('00000000-0000-4000-8000-000000000003', 'a', '2026-10-14 18:59Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000003', 'b', '2026-10-14 19:00Z');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000003', 'Asia/Seoul', '2026-10-15 19:00Z', 30),
  array['2026-10-13 19:00:00+00 0/0 6000/1 0/0', '2026-10-14 19:00:00+00 0/0 6000/1 0/0'],
  'an answer at 03:59 in Seoul belongs to the day before, one at 04:00 to its own');

-- A card's first answer and its second the same day.
select pg_temp.answer('00000000-0000-4000-8000-000000000004', 'a', '2026-10-11 12:00Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000004', 'a', '2026-10-11 12:01Z', 4000);
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000004', 'UTC', '2026-10-14 04:00Z', 30),
  array['2026-10-11 04:00:00+00 4000/1 6000/1 0/0'],
  'a card''s first answer is a first answer, and its next a review, though not of a review card');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000004', 'UTC', '2026-10-11 12:01Z', 30),
  array['2026-10-11 04:00:00+00 0/0 6000/1 0/0'],
  'answers at or after the time given are left out');
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000004', 'UTC', '2026-10-10 04:00Z', 30),
  null,
  'no answer before the time given: no study day');

-- Two new cards, one missed first, then two review cards, one missed first and known after, one
-- known first and missed after.
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'a', '2026-10-11 12:00Z', 6000, 'again');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'a', '2026-10-11 12:01Z', 6000, 'again');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'b', '2026-10-11 12:02Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'b', '2026-10-11 12:03Z', 6000, 'again');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'a', '2026-10-12 12:00Z', 6000, 'again');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'a', '2026-10-12 12:01Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'b', '2026-10-12 12:02Z');
select pg_temp.answer('00000000-0000-4000-8000-000000000005', 'b', '2026-10-12 12:03Z', 6000, 'again');
select is(
  pg_temp.misses_of('00000000-0000-4000-8000-000000000005', '2026-10-14 04:00Z'),
  array['2026-10-11 04:00:00+00 1/2 0/0', '2026-10-12 04:00:00+00 0/0 1/2'],
  'a new card is missed by its first answer, and a review card by its first of the day, whatever comes after');
select is(
  pg_temp.misses_of('00000000-0000-4000-8000-000000000004', '2026-10-14 04:00Z'),
  array['2026-10-11 04:00:00+00 0/1 0/0'],
  'control: a card known at its first answer is not missed');

-- Only the caller's answers: user 4 reads none of user 1's.
select is(
  pg_temp.days_of('00000000-0000-4000-8000-000000000004', 'UTC', '2026-10-11 04:00Z', 30),
  null,
  'another user''s answers are not read: user 1''s 8th and 10th are not this user''s');

select throws_ok(
  $$select pg_temp.days_of('00000000-0000-4000-8000-000000000001', 'Mars/Olympus', '2026-10-14 04:00Z', 30)$$,
  '22023', null, 'a zone Postgres does not know raises');

select function_privs_are('public', 'study_days_before',
  array['text', 'timestamp with time zone', 'integer', 'integer'],
  'authenticated', array['EXECUTE'], 'authenticated may read its study days');
select function_privs_are('public', 'study_days_before',
  array['text', 'timestamp with time zone', 'integer', 'integer'],
  'anon', array[]::text[], 'anon may not');
select results_eq(
  $$select prosecdef, provolatile = 's', proconfig = array['search_path=""'] from pg_proc
    where oid = 'public.study_days_before(text, timestamptz, integer, integer)'::regprocedure$$,
  $$values (false, true, true)$$,
  'it runs as the caller, is stable, and sets an empty search_path');

select * from finish();
rollback;
