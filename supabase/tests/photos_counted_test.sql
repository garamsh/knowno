-- private.photos_counted (ADR 0309): a photo that made no cards does not count, up to a number a
-- month by plan; one still being read counts, so photos sent at once cannot pass the limit; one
-- left without an outcome stops counting after 5 minutes; and begin_extraction,
-- extraction_allowance, my_plan and the admin's reads all count by it.
begin;
select plan(37);

insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', vault.create_secret('sk-or-test-key-0000'), '0000');
delete from private.plan_versions where plan in ('free', 'pro');
insert into private.plan_versions (plan, quota, amount, starts_at) values
  ('free', 'monthly', 2, date_trunc('month', now(), 'Asia/Seoul') - interval '90 days'),
  ('pro', 'monthly', 100, date_trunc('month', now(), 'Asia/Seoul') - interval '90 days');
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
  values ('free', 'openrouter', 'vendor/free-model', 1)
  returning id, plan
)
insert into private.ai_configuration_labels (plan, label, configuration_id)
  select c.plan, 'active', c.id from c
  on conflict (plan, label) do update set configuration_id = excluded.configuration_id;

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'free@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'past@example.com');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');

create function pg_temp.sign_in(who text) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-4000-8000-00000000000' || who, 'role', 'authenticated')::text,
    true);
end;
$$;

-- B begins a photo, answering its usage row, null when it is refused.
create function pg_temp.begin_photo() returns bigint language sql as $$
  select usage_id from public.begin_extraction('00000000-0000-4000-8000-00000000000b');
$$;

-- Ends the photo [usage] as extract-cards records it.
create function pg_temp.finish(usage bigint, outcome text) returns void language sql as $$
  select public.finish_extraction(usage, outcome, 1, 1000,
    case outcome when 'ok' then 3 else 0 end, 0,
    case when outcome in ('ok', 'no_cards') then array[]::text[]
      when outcome = 'model_error' then array['timeout'] else array[outcome] end);
$$;

-- What B's allowance says is used.
create function pg_temp.used() returns integer language plpgsql as $$
begin
  perform pg_temp.sign_in('b');
  return (select used from public.extraction_allowance());
end;
$$;

create temp table photos (n integer, id bigint);

-- Photos being read at once.

insert into photos values (1, pg_temp.begin_photo()), (2, pg_temp.begin_photo());
select isnt((select id from photos where n = 2), null, 'two photos of a limit of 2 are let through');
select is(pg_temp.begin_photo(), null, 'a third is refused while both are being read');
select is(pg_temp.used(), 2, 'a photo being read counts');

-- Each way of making no cards.

select pg_temp.finish((select id from photos where n = 1), 'ok');
select is(pg_temp.used(), 2, 'control: a photo that made cards counts');
select is(pg_temp.begin_photo(), null, 'and the limit stands');
select pg_temp.finish((select id from photos where n = 2), 'no_cards');
select is(pg_temp.used(), 1, 'a photo with no cards does not');
insert into photos values (3, pg_temp.begin_photo());
select isnt((select id from photos where n = 3), null, 'so the next is let through');
select is(pg_temp.begin_photo(), null, 'alone');
select pg_temp.finish((select id from photos where n = 3), 'model_error');
select is(pg_temp.used(), 1, 'nor does one the model timed out on');
insert into photos values (4, pg_temp.begin_photo());
select pg_temp.finish((select id from photos where n = 4), 'invalid_output');
select is(pg_temp.used(), 1, 'nor one the model answered wrongly');
select public.give_back_extraction((select id from photos where n = 4));
select is(pg_temp.used(), 1, 'one given back too is left out once');

-- Every reader agrees, and the records stay.

select is((select used from public.my_plan()), 1, 'my_plan counts the same');
select pg_temp.sign_in('a');
select is((select used from public.admin_user_plan('00000000-0000-4000-8000-00000000000b')), 1,
  'so does the admin''s read of the plan');
select results_eq(
  $$select month_photos, limit_reached from public.admin_users('free@example.com')$$,
  $$values (1::bigint, false)$$, 'and the admin''s list of users');
select is((select count(*) from private.extraction_calls as c join photos as p on p.id = c.usage_id),
  4::bigint, 'every photo keeps its call record');

-- A request stopped before its outcome was recorded, and an outcome recorded late. C's photos are
-- in the middle of last month, so none meets this month's start.

create temp table month as
  select date_trunc('month', date_trunc('month', now(), 'Asia/Seoul') - interval '1 day', 'Asia/Seoul') as start;

-- Records a photo of C [after] the start of last month, and its call with [outcome].
create function pg_temp.past(after interval, outcome text) returns bigint language plpgsql as $$
declare
  usage bigint;
begin
  insert into public.extraction_usage (user_id, created_at)
    select '00000000-0000-4000-8000-00000000000c', m.start + after from month as m
    returning id into usage;
  insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
    values (usage, 'free', 'openrouter', 'vendor/free-model', 1);
  if outcome is not null then
    perform pg_temp.finish(usage, outcome);
  end if;
  return usage;
end;
$$;

-- C's photos counted since [after] the start of last month, on [plan].
create function pg_temp.counted(plan text default 'free', after interval default '0') returns integer
language sql as $$
  select private.photos_counted('00000000-0000-4000-8000-00000000000c', plan, m.start + after)
  from month as m;
$$;

insert into photos values (5, pg_temp.past('10 days', null));
select is(pg_temp.counted(), 0, 'a photo with no outcome after 5 minutes does not count');
select pg_temp.finish((select id from photos where n = 5), 'ok');
select is(pg_temp.counted(), 1, 'and counts once cards are recorded for it after all');
delete from public.extraction_usage where user_id = '00000000-0000-4000-8000-00000000000b';
insert into photos values (6, pg_temp.begin_photo());
update public.extraction_usage set created_at = now() - interval '4 minutes'
  where id = (select id from photos where n = 6);
select is(
  private.photos_counted('00000000-0000-4000-8000-00000000000b', 'free',
    now() - interval '4 minutes'), 1, 'control: 4 minutes in, it still counts');

-- What the user is shown and what refuses a photo change together.

delete from public.extraction_usage where user_id = '00000000-0000-4000-8000-00000000000b';
insert into photos values (7, pg_temp.begin_photo()), (8, pg_temp.begin_photo());
select is(pg_temp.used(), 2, 'two photos being read are shown as used');
select is(pg_temp.begin_photo(), null, 'and refuse a third');
update public.extraction_usage set created_at = now() - interval '5 minutes 1 second'
  where id in (select id from photos where n in (7, 8));
select is(pg_temp.used(), 0, 'left without an outcome for 5 minutes, neither is shown');
select is((select used from public.my_plan()), 0, 'nor in the plan');
insert into photos values (9, pg_temp.begin_photo()), (10, pg_temp.begin_photo());
select isnt((select id from photos where n = 10), null, 'and two more are let through');
select is(pg_temp.begin_photo(), null, 'but no third');

-- A photo across the turn of a month belongs to the month it began in.

select pg_temp.past('-1 second', 'ok');
select is(pg_temp.counted(), 1, 'one begun before the month and ended in it is not the month''s');
select pg_temp.past('0', 'ok');
select is(pg_temp.counted(), 2, 'control: one begun as it starts is');
select pg_temp.past('-1 second', 'no_cards');

-- The most given back in a month.

do $$ begin
  for n in 1..10 loop perform pg_temp.past(interval '11 days' + n * interval '1 minute', 'no_cards'); end loop;
end $$;
select is(pg_temp.counted(), 2, '10 failures in a month do not count on Free, the month before''s apart');
select pg_temp.past('12 days', 'no_cards');
select is(pg_temp.counted(), 3, 'the 11th does');
select is(pg_temp.counted('free', '12 days'), 1, 'also where the period is that day alone');
select is(pg_temp.counted('pro'), 2, 'and does not on Pro');
do $$ begin
  for n in 1..40 loop perform pg_temp.past(interval '13 days' + n * interval '1 minute', 'model_error'); end loop;
end $$;
select is(pg_temp.counted('pro'), 3, 'where the 51st does');

-- The admin's list of users at their limit, with a limit of 10: 5 photos that made cards and 15
-- given back, 5 of them past the number for Free.

update private.plan_versions set amount = 10 where plan = 'free';
insert into auth.users (id, email)
  values ('00000000-0000-4000-8000-00000000000d', 'full@example.com');
with u as (
  insert into public.extraction_usage (user_id, given_back_at)
  select '00000000-0000-4000-8000-00000000000d', case when n > 5 then now() end
  from generate_series(1, 20) as n
  returning id
)
insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
  select u.id, 'free', 'openrouter', 'vendor/free-model', 1 from u;
select pg_temp.finish(u.id, 'ok') from public.extraction_usage as u
  where u.user_id = '00000000-0000-4000-8000-00000000000d';
select pg_temp.sign_in('a');
select results_eq(
  $$select month_photos, limit_reached from public.admin_users('full@example.com')$$,
  $$values (10::bigint, true)$$, 'photos given back past the number count in the admin''s list');
select results_eq($$select email from public.admin_users('full@example.com', at_limit => true)$$,
  $$values ('full@example.com')$$, 'and its user is among those at the limit');

-- Who may run it, and the revert.

select function_privs_are('private', 'photos_counted', array['uuid', 'text', 'timestamp with time zone'],
  'authenticated', array[]::text[], 'a signed-in user may not count');
select function_privs_are('public', 'finish_extraction',
  array['bigint', 'text', 'integer', 'integer', 'integer', 'integer', 'text[]', 'boolean', 'integer', 'uuid',
    'integer', 'integer', 'integer', 'boolean'],
  'authenticated', array[]::text[], 'nor say how a photo ended');
select lives_ok($$select private.revert_photos_counted()$$, 'the revert runs');
select is(pg_temp.counted(), 53, 'and every photo counts again');

select * from finish();
rollback;
