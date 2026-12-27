-- Photos of one user sent at one moment: five connections ask begin_extraction together with two
-- photos of the month left, and two begin. The lock each takes is held here until all five wait for
-- it. The user is committed, so the connections see it, and is deleted at the end; this transaction
-- writes no row they would wait for.
begin;
select plan(2);
set local statement_timeout = '20s';

create extension if not exists dblink;
create function pg_temp.link(n integer) returns text language sql as $$ select 'photo' || n $$;
select dblink_connect(pg_temp.link(n), format(
    'host=%s dbname=%s port=%s user=postgres password=postgres',
    host(inet_server_addr()), current_database(), current_setting('port')))
  from generate_series(1, 5) as n;
create temp table keyed as select committed from dblink(pg_temp.link(1), $$
  with made as (
    insert into private.provider_keys (provider, secret_id, last_four)
    select l.provider, gen_random_uuid(), '1111' from (
      select c.provider from private.ai_configuration_labels as l
      join private.ai_configurations as c on c.id = l.configuration_id
      where l.plan = 'free' and l.label = 'active') as l
    on conflict do nothing returning provider)
  select provider from made$$) as made (committed text);
select dblink_exec(pg_temp.link(1), $$
  insert into auth.users (id, email) values
    ('00000000-0000-4000-8000-0000000000f5', 'together@example.com')$$);
-- All but two of the month's photos of Free's version as the migrations leave it.
select dblink_exec(pg_temp.link(1), $$
  insert into public.extraction_usage (user_id)
  select '00000000-0000-4000-8000-0000000000f5' from private.entitlement_of(
    '00000000-0000-4000-8000-0000000000f5') as e, generate_series(1, e.amount - 2)$$);
select pg_advisory_lock(hashtextextended('00000000-0000-4000-8000-0000000000f5', 1));
select dblink_send_query(pg_temp.link(n), $$
  select allowed from public.begin_extraction('00000000-0000-4000-8000-0000000000f5')$$)
  from generate_series(1, 5) as n;
do $$
begin
  for i in 1..200 loop
    exit when (select count(*) from pg_locks where locktype = 'advisory' and not granted) = 5;
    perform pg_sleep(0.02);
  end loop;
end;
$$;
select is((select count(*) from pg_locks where locktype = 'advisory' and not granted), 5::bigint,
  'control: five requests of one user wait at one moment');
select pg_advisory_unlock(hashtextextended('00000000-0000-4000-8000-0000000000f5', 1));
create temp table answered as
  select a.allowed from generate_series(1, 5) as n,
    lateral dblink_get_result(pg_temp.link(n)) as a (allowed boolean);
select is((select count(*) from answered where allowed), 2::bigint,
  'and only the two the month had left begin');
select count(*) from generate_series(1, 5) as n,
  lateral dblink_get_result(pg_temp.link(n)) as a (allowed boolean);
select dblink_exec(pg_temp.link(1), $$
  delete from auth.users where id = '00000000-0000-4000-8000-0000000000f5'$$);
select dblink_exec(pg_temp.link(1), format(
  'delete from private.provider_keys where provider = %L', committed)) from keyed;
select dblink_disconnect(pg_temp.link(n)) from generate_series(1, 5) as n;

select * from finish();
rollback;
