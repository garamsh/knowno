-- The admin area's scheduled jobs (ADR 0296): an admin alone reads each job's latest finished run,
-- without the error text.
begin;
select plan(5);

create function pg_temp.id(who text) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;
grant execute on function pg_temp.id(text) to public;

insert into auth.users (id, email) values
  (pg_temp.id('a'), 'admin@example.com'), (pg_temp.id('b'), 'bora@example.com');
insert into private.admins (user_id) values (pg_temp.id('a'));

select cron.schedule('test-ran', '0 0 1 1 *', 'select 1');
select cron.schedule('test-never-ran', '0 0 1 1 *', 'select 1');
-- The run ids are given, since the tests' role may not draw from the sequence.
insert into cron.job_run_details (runid, jobid, status, return_message, start_time)
  select 9000000000 + r.n, j.jobid, r.status, 'secret detail', r.start_time
  from cron.job as j,
    (values (1, 'succeeded', now() - interval '3 days'),
      (2, 'failed', now() - interval '2 days'),
      (3, 'running', now() - interval '1 day')) as r (n, status, start_time)
  where j.jobname = 'test-ran'
  order by r.n;

create function pg_temp.sign_in(who text) returns void language plpgsql as $$
begin
  if who is null then
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  else
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claims',
      format('{"sub":"%s","role":"authenticated"}', pg_temp.id(who)), true);
  end if;
end;
$$;
grant execute on function pg_temp.sign_in(text) to public;

select pg_temp.sign_in('b');
select throws_ok('select * from public.admin_job_status()', '42501', null,
  'a user who is not an admin reads no job');
select pg_temp.sign_in(null);
select throws_ok('select * from public.admin_job_status()', '42501', null, 'nor does anon');

select pg_temp.sign_in('a');
select results_eq(
  $$ select schedule, last_run_at, succeeded from public.admin_job_status()
    where job = 'test-ran' $$,
  $$ values ('0 0 1 1 *', now() - interval '2 days', false) $$,
  'the latest finished run, not one still running');
select results_eq(
  $$ select last_run_at, succeeded from public.admin_job_status() where job = 'test-never-ran' $$,
  $$ values (null::timestamptz, null::boolean) $$,
  'a job that never ran has neither');
select doesnt_match(
  (select jsonb_agg(to_jsonb(s))::text from public.admin_job_status() as s), 'secret detail',
  'no error text is answered');

select * from finish();
rollback;
