-- The picked study time (ADR 0377): each user reads its own row only and writes it only through
-- save_study_time_choice, which keeps the later pick, takes 10 to 1440 minutes in fives on every plan, and
-- opens to an account when exam mode does.
begin;
select plan(19);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com');
-- a and b are designated early.
insert into private.exam_mode_early (user_id) values
  ('00000000-0000-4000-8000-00000000000a'), ('00000000-0000-4000-8000-00000000000b');
insert into public.study_settings (user_id, daily_minutes, updated_at) values
  ('00000000-0000-4000-8000-00000000000a', 25, now());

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

-- `now()` stands still in a transaction, so each later pick is given a younger age.
create function pg_temp.pick(minutes integer, age interval default '0') returns boolean
language sql as $$
  select public.save_study_time_choice(minutes, now() - age);
$$;

select pg_temp.sign_in('a');
select ok(pg_temp.pick(30, '1 hour'), 'a Free user designated early picks a time');
select results_eq($$select minutes from public.study_time_choices$$, $$values (30)$$,
  'and reads its own row back');
select is(pg_temp.pick(60, '2 hours'), false, 'an older pick changes nothing');
select is(pg_temp.pick(60, '1 hour'), false, 'and nor does an equal one');
select ok(pg_temp.pick(10, '30 minutes'), 'a later pick replaces it');
select ok(pg_temp.pick(1440), 'up to 24 hours');
select throws_ok($$select pg_temp.pick(5)$$, '23514', null, 'under 10 minutes is refused');
select throws_ok($$select pg_temp.pick(1445)$$, '23514', null, 'and so is over 24 hours');
select throws_ok($$select pg_temp.pick(12)$$, '23514', null, 'and a time not in fives');
select throws_ok($$select pg_temp.pick(null)$$, '23502', null, 'a pick is not emptied');
select throws_ok($$update public.study_time_choices set minutes = 20$$, '42501', null,
  'a user cannot write the table itself');
select results_eq($$select daily_minutes from public.study_settings$$, $$values (25)$$,
  'the old study settings are left as they were');
reset role;

select pg_temp.sign_in('b');
select is_empty($$select * from public.study_time_choices$$, 'another user reads no one else''s row');
reset role;

select pg_temp.sign_in('c');
select case when now() < '2027-01-04 00:00+09'
  then throws_ok($$select pg_temp.pick(30)$$, '42501', null,
    'before the opening day the server takes no pick of an account not designated')
  else ok(pg_temp.pick(30), 'from the opening day the server takes every account''s pick') end;
reset role;

select pg_temp.sign_in(null);
select throws_ok($$select pg_temp.pick(30)$$, '42501', null, 'anon picks nothing');
select throws_ok($$select * from public.study_time_choices$$, '42501', null, 'nor reads');
reset role;

insert into private.suspensions (user_id, reason) values
  ('00000000-0000-4000-8000-00000000000b', 'x');
select pg_temp.sign_in('b');
select throws_ok($$select pg_temp.pick(30)$$, '42501', null, 'a suspended account picks nothing');
reset role;

select results_eq($$select count(*) from public.study_time_choices$$, $$values (1::bigint)$$,
  'one row a user');
delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';
select is_empty($$select * from public.study_time_choices$$, 'the row deletes with its user');

select * from finish();
rollback;
