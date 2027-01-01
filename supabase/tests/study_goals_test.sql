-- Each study day's goal (ADR 0331): a user reads its own rows alone and writes them only through
-- save_study_goals, which merges two devices' copies of a day as the shared cases of
-- supabase/fixtures/study-goals/merge.json say, handed over by scripts/test-db.ts as the database
-- setting `knowno.study_goal_merges`, and leaves out a day before the first one kept and a day no
-- time zone has begun.
begin;

create temp table merges as
select each.number::int as n, each.item->>'name' as name, each.item as item,
  '2026-12-01'::date + each.number::int as day
from jsonb_array_elements(current_setting('knowno.study_goal_merges')::jsonb)
  with ordinality as each (item, number);
grant select on merges to authenticated;

select plan(36 + (select count(*)::int from merges));

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com');
insert into private.suspensions (user_id, reason)
  values ('00000000-0000-4000-8000-00000000000c', 'test');

-- Signs in as the user whose id ends in [who], or as anon for null.
create function pg_temp.sign_in(who text) returns void language plpgsql as $$
begin
  if who is null then
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  else
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claims',
      format('{"sub":"00000000-0000-4000-8000-00000000000%s","role":"authenticated"}', who), true);
  end if;
end;
$$;

-- One [day] as save_study_goals takes it.
create function pg_temp.goal(day date, goal integer, finished integer, met boolean, at timestamptz)
returns jsonb language sql as $$
  select jsonb_build_object('day', $1, 'goal', $2, 'finished', $3, 'met', $4, 'updated_at', $5)
$$;
create function pg_temp.goal(day date, copy jsonb) returns jsonb language sql as $$
  select pg_temp.goal($1, ($2->>'goal')::integer, ($2->>'finished')::integer,
    ($2->>'met')::boolean, ($2->>'updatedAt')::timestamptz)
$$;

-- No day is kept, however late it is sent, and a request that holds one is answered all the same.
select is_empty(
  $$select d::date from generate_series('2026-12-25'::date, '2027-01-20', '1 day') as d
    where private.keeps_study_goal(d::date, '2027-06-01 12:00Z')$$,
  'no day is kept');
select pg_temp.sign_in('a');
select is_empty(
  $$select * from public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-02', 20, 20, true, now())))$$,
  'a day an installed app sends is left out of the answer');
select is_empty($$select 1 from public.study_goals$$, 'and is not stored');
reset role;

-- The rest runs with a first day that comes, so that it can store rows. The last day is still the
-- function's own.
do $$ begin execute replace(
  pg_get_functiondef('private.keeps_study_goal(date, timestamptz)'::regprocedure),
  quote_literal('infinity'), quote_literal('2026-11-01')); end $$;

-- 2027-01-06 04:00 in UTC+14 is 14:00 UTC on the 5th.
select results_eq(
  $$select d::date from generate_series('2026-10-25'::date, '2027-01-20', '1 day') as d
    where private.keeps_study_goal(d::date, '2026-11-02 13:59:59Z') order by 1$$,
  $$values ('2026-11-01'::date), ('2026-11-02'::date)$$,
  'the days kept are those from the first to the last begun in the first time zone');
select ok(private.keeps_study_goal('2027-01-06', '2027-01-05 14:00Z')
    and not private.keeps_study_goal('2027-01-06', '2027-01-05 13:59:59Z'),
  'which takes the next day in at 04:00 there');
select ok(not private.keeps_study_goal('2026-10-31', '2027-06-01 12:00Z'),
  'the day before the first is left out however late it is sent');

select pg_temp.sign_in('a');

-- Each shared case, one day apart, both copies saved in the order the server gets them.
do $$ begin perform public.save_study_goals(
  (select jsonb_agg(pg_temp.goal(m.day, m.item->'stored')) from merges as m)); end $$;
do $$ begin perform public.save_study_goals(
  (select jsonb_agg(pg_temp.goal(m.day, m.item->'saved')) from merges as m)); end $$;
select is(
  (select pg_temp.goal(g.day, g.goal, g.finished, g.met, g.updated_at)
    from public.study_goals as g where g.day = m.day),
  pg_temp.goal(m.day, m.item->'kept'), 'keeps ' || m.name)
from merges as m order by m.n;

select results_eq(
  $$select * from public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-01', 20, 3, false, now()),
    pg_temp.goal('2026-11-02', 20, 20, true, now())))$$,
  $$values ('2026-11-01'::date), ('2026-11-02'::date)$$,
  'several days are saved at once, each answered');
select is_empty($$select * from public.save_study_goals('[]')$$, 'no day is saved for none');
select ok(
  (select g.revision from public.study_goals as g where g.day = '2026-11-02')
    > (select max(g.revision) from public.study_goals as g where g.day > '2026-12-01'),
  'a day saved later has a later revision, which a pull reads from');

-- The day that has begun in UTC+14, the first zone to reach it, and the one after.
create temp table edge as
select (now() at time zone 'UTC' + interval '10 hours')::date as begun;
select results_eq(
  $$select * from public.save_study_goals((select jsonb_build_array(
    pg_temp.goal(e.begun + 1, 20, 1, false, now()),
    pg_temp.goal(e.begun + 400, 20, 1, false, now()),
    pg_temp.goal(e.begun, 20, 2, false, now())) from edge as e))$$,
  $$select begun from edge$$,
  'days no zone has begun are left out, and the day beside them is saved');
select is_empty($$select 1 from public.study_goals as g, edge where g.day > edge.begun$$,
  'and none of them is stored');

select results_eq(
  $$select * from public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-10-31', 20, 1, false, now()),
    pg_temp.goal('2026-11-05', 20, 2, false, now())))$$,
  $$values ('2026-11-05'::date)$$,
  'a day before the first is left out, and the day beside it is saved');
select is_empty($$select 1 from public.study_goals as g where g.day < '2026-11-01'$$,
  'and is not stored');

select results_eq(
  $$select * from public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-06', 20, 20, true, '2026-11-06 10:00Z'),
    pg_temp.goal('2026-11-06', 25, 21, false, '2026-11-06 11:00Z'),
    pg_temp.goal('2026-11-06', 0, 0, false, '2026-11-06 12:00Z')))$$,
  $$values ('2026-11-06'::date)$$, 'a day given more than once is answered once');
select results_eq(
  $$select g.goal, g.finished, g.met, g.updated_at from public.study_goals as g
    where g.day = '2026-11-06'$$,
  $$values (25, 21, true, '2026-11-06 11:00Z'::timestamptz)$$,
  'and stored as its copies merged');

create temp table before as
select g.day, g.revision from public.study_goals as g where g.day in ('2026-11-02', '2026-11-06');
do $$ begin perform public.save_study_goals(jsonb_build_array(
  pg_temp.goal('2026-11-06', 25, 21, true, '2026-11-06 11:00Z'),
  pg_temp.goal('2026-11-02', 20, 20, true, '2026-11-02 10:00Z'),
  pg_temp.goal('2026-11-05', 20, 3, false, now() + interval '1 second'))); end $$;
select results_eq(
  $$select g.day, g.revision from public.study_goals as g join before using (day) order by 1$$,
  $$select * from before order by 1$$,
  'a day sent again, or changed by nothing in it, keeps its revision');
select is((select g.finished from public.study_goals as g where g.day = '2026-11-05'), 3,
  'beside one that is written');

select throws_ok(
  $$select public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-03', 5, 6, false, now())))$$, '23514', null,
  'more cards finished than the goal are refused');
select throws_ok(
  $$select public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-03', -1, 0, false, now())))$$, '23514', null, 'and a goal below zero');
select throws_ok(
  $$select public.save_study_goals('[{"day": "2026-11-03", "goal": 5, "finished": 1}]')$$, '23502',
  null, 'and a day with a part missing');
select throws_ok(
  format($$select public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-05', 20, 4, false, now() + interval '1 hour') - %L))$$, part),
  '23502', null, 'as a day stored already is, without its ' || part)
from unnest(array['day', 'goal', 'finished', 'met', 'updated_at']) as part;
select is((select g.finished from public.study_goals as g where g.day = '2026-11-05'), 3,
  'which stays as it was');
select throws_ok(
  $$insert into public.study_goals (user_id, day, goal, finished, met, updated_at)
    values ('00000000-0000-4000-8000-00000000000a', '2026-11-04', 1, 1, true, now())$$,
  '42501', null, 'a user cannot write the table itself, past the merge');
select throws_ok($$update public.study_goals set met = true$$, '42501', null, 'nor change it');
select throws_ok($$delete from public.study_goals$$, '42501', null, 'nor delete from it');
reset role;

select pg_temp.sign_in('b');
select is_empty($$select * from public.study_goals$$, 'another user reads no one else''s day');
select lives_ok(
  $$select public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-02', 9, 1, false, now())))$$, 'and saves the same day as its own');
reset role;
select results_eq(
  $$select right(g.user_id::text, 1), g.goal from public.study_goals as g
    where g.day = '2026-11-02' order by 1$$,
  $$values ('a', 20), ('b', 9)$$, 'which leaves the other''s as it was');

select pg_temp.sign_in('c');
select throws_ok(
  $$select public.save_study_goals(jsonb_build_array(
    pg_temp.goal('2026-11-02', 9, 1, false, now())))$$, '42501', null,
  'a suspended account saves nothing');
reset role;
select pg_temp.sign_in(null);
select throws_ok($$select public.save_study_goals('[]')$$, '42501', null, 'nor does anon');
select throws_ok($$select * from public.study_goals$$, '42501', null, 'which reads nothing');
reset role;

delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';
select results_eq($$select distinct right(user_id::text, 1) from public.study_goals$$,
  $$values ('b')$$, 'a user''s days delete with the user, and no one else''s');

select * from finish();
rollback;
