-- Exam mode (ADR 0372): each user reads its own row only and writes it only through save_exam,
-- which keeps the later change, needs the mode open and, but to turn it off, a plan above Free, and
-- takes only the user's own notes and a day from the one it was set on to two years ahead.
begin;
select plan(28);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com');
insert into public.decks (id, user_id, name, visibility, published_at, created_at, updated_at) values
  ('00000000-0000-4000-8000-0000000000a1', '00000000-0000-4000-8000-00000000000a', 'one', 'private', null, now(), now()),
  ('00000000-0000-4000-8000-0000000000a2', '00000000-0000-4000-8000-00000000000a', 'two', 'private', null, now(), now()),
  ('00000000-0000-4000-8000-0000000000b1', '00000000-0000-4000-8000-00000000000b', 'b', 'private', null, now(), now()),
  ('00000000-0000-4000-8000-0000000000c1', '00000000-0000-4000-8000-00000000000c', 'c', 'private', null, now(), now());
-- a and c pay; b is Free.
insert into private.user_plans (user_id, plan, version_id)
  select u.id::uuid, 'pro', (private.plan_version_at('pro', now())).id
  from (values ('00000000-0000-4000-8000-00000000000a'),
    ('00000000-0000-4000-8000-00000000000c')) as u(id);
-- a and b are designated early.
insert into private.exam_mode_early (user_id) values
  ('00000000-0000-4000-8000-00000000000a'), ('00000000-0000-4000-8000-00000000000b');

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

-- Saves an exam [days] from today over the notes ending in [notes], set [age] ago.
create function pg_temp.save(days integer, notes text[], age interval default '0') returns boolean
language sql as $$
  select public.save_exam(current_date + days,
    array(select ('00000000-0000-4000-8000-0000000000' || n)::uuid from unnest(notes) as n),
    now() - age);
$$;

-- `now()` stands still in a transaction, so each later save is given a younger age.
select pg_temp.sign_in('a');
select ok(public.exam_mode_open(), 'the mode is open to a designated account');
select ok(pg_temp.save(30, '{a1,a2}', '1 hour'), 'a paying user turns exam mode on');
select results_eq($$select exam_date, cardinality(deck_ids) from public.exams$$,
  $$values (current_date + 30, 2)$$, 'and reads its own row back');
select is(pg_temp.save(40, '{a1}', '2 hours'), false, 'an older change changes nothing');
select is(pg_temp.save(40, '{a1}', '1 hour'), false, 'and nor does an equal one');
select ok(pg_temp.save(40, '{a1}', '30 minutes'), 'a later change replaces it');
select throws_ok($$select pg_temp.save(-3, '{a1}')$$, '23514', null, 'a past day is refused');
select throws_ok($$select pg_temp.save(800, '{a1}')$$, '23514', null,
  'and one over two years ahead');
select ok(public.save_exam(current_date - 3,
    array['00000000-0000-4000-8000-0000000000a1']::uuid[], now() - interval '10 days') is false,
  'a day that had not passed when it was set is taken, and loses to the later row');
select throws_ok($$select pg_temp.save(30, '{}')$$, '23514', null, 'an exam is on some note');
select throws_ok($$select pg_temp.save(30, '{b1}')$$, '42501', null,
  'and on no one else''s note');
select throws_ok(
  $$select public.save_exam(null, array['00000000-0000-4000-8000-0000000000a1']::uuid[], now())$$,
  '23514', null, 'an exam turned off keeps no note');
select throws_ok($$select public.save_exam(current_date + 30, null, now())$$, '23502', null,
  'a missing part is refused');
select throws_ok(
  $$update public.exams set exam_date = current_date$$, '42501', null,
  'a user cannot write the table itself');
reset role;

select pg_temp.sign_in('b');
select is_empty($$select * from public.exams$$, 'another user reads no one else''s row');
select throws_ok($$select pg_temp.save(30, '{b1}')$$, '42501', null,
  'a Free user turns nothing on');
select ok(public.save_exam(null, '{}', now()), 'and may turn it off');
reset role;

-- The clock cannot be set, so the day the function names is read from its body.
select matches((select prosrc from pg_proc where oid = 'public.exam_mode_open()'::regprocedure),
  '2027-01-04 00:00[+]09', 'the mode opens to every account on 2027-01-04 in Korea');

select pg_temp.sign_in('c');
select is(public.exam_mode_open(), now() >= '2027-01-04 00:00+09',
  'to an account not designated, the mode opens on its day');
select case when now() < '2027-01-04 00:00+09'
  then throws_ok($$select pg_temp.save(30, '{c1}')$$, '42501', null,
    'until when the server takes no exam of it')
  else ok(pg_temp.save(30, '{c1}'), 'from when the server takes its exam') end;
select throws_ok($$select * from private.exam_mode_early$$, '42501', null,
  'a user cannot read who is designated');
reset role;

select pg_temp.sign_in(null);
select throws_ok($$select public.save_exam(null, '{}', now())$$, '42501', null,
  'anon saves nothing');
select throws_ok($$select public.exam_mode_open()$$, '42501', null, 'nor asks');
select throws_ok($$select * from public.exams$$, '42501', null, 'nor reads');
reset role;

-- A plan that ends keeps the row, and turning off stays allowed.
delete from private.user_plans where user_id = '00000000-0000-4000-8000-00000000000a';
select pg_temp.sign_in('a');
select throws_ok($$select pg_temp.save(30, '{a1}')$$, '42501', null,
  'an ended plan changes no exam');
select ok(public.save_exam(null, '{}', now()), 'and turns it off');
select results_eq($$select exam_date, cardinality(deck_ids) from public.exams$$,
  $$values (null::date, 0)$$, 'leaving a row with no day and no note');
reset role;

delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';
select is_empty(
  $$select * from public.exams where user_id = '00000000-0000-4000-8000-00000000000a'$$,
  'the row deletes with its user');

select * from finish();
rollback;
