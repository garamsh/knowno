-- study_days_before on the shared fixture, supabase/fixtures/study-day/plan.json, which
-- scripts/test-db.ts hands this test as the database setting `knowno.study_day_fixtures`: each
-- history's answers total to the study days listed, as the phone's and the web's tests read them.
begin;

create temp table histories as
select each.number::int as n, each.history->>'name' as name, each.history as history,
  ('00000000-0000-4000-8000-' || lpad(each.number::text, 12, '0'))::uuid as user_id
from jsonb_array_elements(current_setting('knowno.study_day_fixtures')::jsonb)
  with ordinality as each (history, number);

select plan(1 + (select count(*)::int from histories));

insert into auth.users (id, email) select user_id, n || '@example.com' from histories;

-- Written in replica mode, which skips the foreign keys and the revision trigger, since the
-- function reads only the answer's card, rating, time and duration.
set local session_replication_role = replica;
insert into public.reviews
  (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at, revision)
select gen_random_uuid(), h.user_id, md5(a->>0)::uuid,
  case when (a->>3)::boolean is false then 'again' else 'good' end, (a->>1)::timestamptz,
  (a->>2)::int, (a->>1)::timestamptz, 0
from histories as h, jsonb_array_elements(h.history->'answers') as a;
set local session_replication_role = origin;

-- What study_days_before returns to [who], signed in, before the day starting at [before], in the
-- fixture's names, oldest first.
create function pg_temp.days_of(who uuid, time_zone text, before timestamptz) returns jsonb
language plpgsql as $$
declare
  result jsonb;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', who, 'role', 'authenticated')::text, true);
  set local role authenticated;
  select coalesce(jsonb_agg(jsonb_build_object(
      'start', to_char(d.day_start at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
      'reviewMs', d.review_ms, 'reviews', d.reviews,
      'firstMs', d.first_ms, 'firstAnswers', d.first_answers,
      'reviewCardMs', d.review_card_ms, 'reviewCards', d.review_cards,
      'firstMisses', d.first_misses, 'reviewMisses', d.review_misses
    ) order by d.day_start), '[]')
    into result
    from public.study_days_before(time_zone, before, 30, 30000) as d;
  reset role;
  return result;
end;
$$;

select cmp_ok((select count(*) from public.reviews), '>', 0::bigint, 'the fixture stored answers');

select is(
  pg_temp.days_of(user_id, history->>'timeZone', (history->>'before')::timestamptz),
  history->'days',
  name)
from histories order by n;

select * from finish();
rollback;
