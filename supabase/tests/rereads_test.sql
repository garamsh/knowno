-- Reading a photo again (ADR 0315): closed for every plan until an admin opens it; only the photo
-- the cards were made of, within a day and once, one that made no card counting for nothing; the
-- month's and the day's limits; its cost in the month's; the marks deleted after a day; the admin
-- functions, the privileges and the revert.
begin;
select plan(75);

-- A is an admin, so on 스페셜; B is on Free, C on Pro.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', gen_random_uuid(), '1111') on conflict do nothing;
insert into private.user_plans (user_id, plan, version_id)
  values ('00000000-0000-4000-8000-00000000000c', 'pro', (private.plan_version_at('pro', now())).id);
delete from private.ai_configuration_labels where label = 'test';

create function pg_temp.id_of(who text) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;

create function pg_temp.sign_in(who text, ago interval default '1 minute') returns void
language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', pg_temp.id_of(who),
    'role', 'authenticated', 'amr', jsonb_build_array(jsonb_build_object('method', 'oauth',
      'timestamp', extract(epoch from now() - ago))))::text, true);
end;
$$;
grant execute on function pg_temp.id_of(text), pg_temp.sign_in(text, interval) to public;

-- 32 bytes of [byte], as a photo's mark.
create function pg_temp.mark(byte text) returns bytea language sql immutable as $$
  select decode(repeat(byte, 32), 'hex');
$$;

grant execute on function pg_temp.mark(text) to public;

create temp table photos (name text primary key, who text, usage_id bigint, id uuid);
grant select on photos to public;

-- A photo of [who] taken [age] ago that made cards, marked 'aa' unless [marked] is false.
create function pg_temp.photo(name text, who text, age interval default '0',
  marked boolean default true) returns void language plpgsql as $$
declare
  usage bigint;
begin
  insert into public.extraction_usage (user_id, created_at)
    values (pg_temp.id_of(who), now() - age) returning id into usage;
  insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
    values (usage, 'free', 'openrouter', 'vendor/model', 1);
  perform public.finish_extraction(usage, 'ok', 1, 1000, 5, 0, '{}'::text[]);
  if marked then
    perform public.mark_photo(usage, pg_temp.mark('aa'));
    update private.photo_marks as m set created_at = now() - age where m.usage_id = usage;
  end if;
  insert into photos values (photo.name, photo.who, usage, public.open_card_set(usage));
end;
$$;

create function pg_temp.set_of(name text) returns uuid language sql stable as $$
  select p.id from photos as p where p.name = set_of.name;
$$;
grant execute on function pg_temp.set_of(text) to public;

-- What the function gets for reading the photo [name] again, as service_role.
create function pg_temp.start(who text, name text, byte text default 'aa')
returns table (verdict text, plan text, reread_limit integer, period text, reread_id bigint,
  provider text, model text, prompt_version_id bigint, prompt text)
language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  return query select * from public.begin_reread(pg_temp.id_of(who),
    (select p.id from photos as p where p.name = start.name), pg_temp.mark(byte));
  perform set_config('role', 'none', true);
end;
$$;

-- Ends the read of [who] that runs, answering how many are left.
create function pg_temp.finish(who text, outcome text default 'ok', output integer default 0)
returns integer language plpgsql as $$
declare
  left_month integer;
  last bigint := (select r.id from private.rereads as r
    where r.user_id = pg_temp.id_of(who) and r.outcome is null);
begin
  perform set_config('role', 'service_role', true);
  left_month := public.finish_reread(last, outcome, case outcome when 'ok' then 7 else 0 end,
    0, output, 20000);
  perform set_config('role', 'none', true);
  return left_month;
end;
$$;

-- The names of the photos of [who] the allowance answers as [done] or as available.
create function pg_temp.answered(who text, done boolean) returns text language plpgsql as $$
declare
  answer record;
  asked uuid[] := (select array_agg(p.id) from photos as p);
begin
  perform pg_temp.sign_in(who);
  select * into answer from public.reread_allowance(asked);
  perform set_config('role', 'none', true);
  return (select coalesce(string_agg(p.name, ' ' order by p.name), '') from photos as p
    where p.id = any(case when done then answer.done else answer.available end));
end;
$$;

-- The seed: closed for everyone, with a model that has a price.

create temp table seeded as select * from private.reread_terms;

select results_eq(
  $$select plan, open, month_limit, day_limit from private.reread_terms
    order by array_position(array['free', 'pro', 'max', 'special'], plan)$$,
  $$values ('free', false, 1, null::integer), ('pro', false, 10, null),
    ('max', false, 10, null), ('special', false, null, 30)$$,
  'reading again is closed for every plan');
select results_eq(
  $$select p.input_usd, p.output_usd from private.reread_model as m
    join private.model_prices as p on p.provider = m.provider and p.model = m.model$$,
  $$values (2::numeric, 10::numeric)$$, 'the model it starts with has a price');

-- Closed, and no photo marked.

select pg_temp.photo('early', 'b');
select is((select count(*) from private.photo_marks), 0::bigint,
  'a photo of a closed plan leaves no mark');

select is((select verdict from pg_temp.start('b', 'early')), 'not_open',
  'no photo is read again while it is closed');
select is(pg_temp.answered('b', false), '', 'and none is offered');
select pg_temp.sign_in('b');
select results_eq($$select open, left_month from public.reread_allowance(null)$$,
  $$values (false, 1)$$, 'the allowance says it is closed');
reset role;

-- The terms, set by an admin alone.

select pg_temp.sign_in('b');
select throws_ok($$select public.admin_set_reread_terms('free', true, null, null)$$, '42501', null,
  'a user who is no admin sets no terms');
select throws_ok($$select * from public.admin_reread_terms()$$, '42501', null, 'nor reads them');
select pg_temp.sign_in('a');
select results_eq(
  $$select public.admin_set_reread_terms(plan, open, month, day) from (values
    ('gold', true, 1, 1), ('free', null, 1, 1), ('free', true, 1001, 1), ('free', true, 1, -1),
    ('free', false, 1, null), ('free', true, null, null), ('pro', true, 10, null),
    ('special', true, null, 2)) as asked (plan, open, month, day)$$,
  $$values ('bad_plan'), ('bad_terms'), ('bad_terms'), ('bad_terms'), ('unchanged'), ('set'),
    ('set'), ('set')$$, 'an admin opens a plan within the bounds');
select results_eq(
  $$select plan, open, month_limit, day_limit, set_by_email from public.admin_reread_terms()$$,
  $$values ('free', true, null::integer, null::integer, 'admin@example.com'),
    ('pro', true, 10, null, 'admin@example.com'), ('max', false, 10, null, null),
    ('special', true, null, 2, 'admin@example.com')$$, 'and reads them with who set them');
reset role;
select results_eq(
  $$select target_id, detail from private.admin_audit where action = 'set_reread_terms'
    order by id desc limit 1$$,
  $$values ('special', '{"open": true, "open_before": false, "month_limit": null,
    "month_limit_before": null, "day_limit": 2, "day_limit_before": 30}'::jsonb)$$,
  'each change is recorded with the terms before');

-- Which photos.

select pg_temp.photo('one', 'b');
select pg_temp.photo('two', 'b');
select pg_temp.photo('hours23', 'b', '23 hours');
select pg_temp.photo('hours24', 'b', '24 hours');
select pg_temp.photo('unmarked', 'b', '0', false);
select pg_temp.photo('week', 'b', '7 days 1 minute');
select pg_temp.photo('returned', 'b');
select public.give_back_extraction((select usage_id from photos where name = 'returned'));
select pg_temp.photo('other', 'c');
create temp table counted as select count(*) as photos from public.extraction_usage;

select is((select count(*) from private.photo_marks as m join photos as p
    on p.usage_id = m.usage_id where p.name = 'one'), 1::bigint, 'one of an open plan leaves one');
select is((select verdict from pg_temp.start('b', 'early')), 'reread_expired',
  'and one made before its plan was opened cannot be read again');
select is(pg_temp.answered('b', false), 'hours23 one two',
  'offered are the caller''s own photos of the last 24 hours that have a mark');
select is(pg_temp.answered('b', true), '', 'none of them read again yet');
select results_eq(
  $$select name, verdict from unnest(array['hours24', 'unmarked', 'week', 'returned', 'other'])
      as name, lateral pg_temp.start('b', name)$$,
  $$values ('hours24', 'reread_expired'), ('unmarked', 'reread_expired'),
    ('week', 'set_not_found'), ('returned', 'set_not_found'), ('other', 'set_not_found')$$,
  'the others are refused each by its reason');
select is((select verdict from pg_temp.start('b', 'nothing')), 'set_not_found',
  'as is a set that is none');
select is((select verdict from pg_temp.start('b', 'one', 'bb')), 'other_photo',
  'and another photo than the cards were made of');
select is((select count(*) from private.rereads), 0::bigint, 'and nothing is recorded');

-- Reading one again.

select results_eq(
  $$select verdict, plan, reread_limit, period, provider, model, prompt_version_id, prompt
    from pg_temp.start('b', 'one')$$,
  $$select 'started', 'free', null::integer, null::text, 'openrouter',
      'anthropic/claude-sonnet-5.6', v.id, v.text
    from private.ai_configuration_labels as l
    join private.ai_configurations as c on c.id = l.configuration_id
    join private.prompt_versions as v on v.id = c.prompt_version_id
    where l.plan = 'free' and l.label = 'active'$$,
  'the same photo starts, with the reread model and the prompt that makes the plan''s cards');
select is((select verdict from pg_temp.start('b', 'two')), 'busy', 'one at a time');
update private.rereads set created_at = now() - interval '151 seconds';
select is((select verdict from pg_temp.start('b', 'two')), 'started',
  'one left without an end holds no other back');
delete from private.rereads where usage_id = (select usage_id from photos where name = 'two');
select is(pg_temp.finish('b'), null, 'it ends, with no limit to count');
select results_eq($$select outcome, cards_returned, output_tokens, latency_ms from private.rereads$$,
  $$values ('ok', 7, 0, 20000)$$, 'and is recorded');
select throws_ok(
  $$select public.finish_reread((select max(id) from private.rereads), 'ok', 1, 1, 1, 1)$$,
  'P0002', null, 'a read ends once');
select is((select verdict from pg_temp.start('b', 'one')), 'reread_done', 'a photo is read again once');
select is(pg_temp.answered('b', true), 'one', 'the allowance names it');
select is(pg_temp.answered('b', false), 'hours23 two', 'and offers it no more');
select is((select count(*) from public.extraction_usage), (select photos from counted),
  'it is no photo of the plan''s limit');
select is(public.open_card_set((select usage_id from photos where name = 'one')),
  pg_temp.set_of('one'), 'and the set is the one it was');

-- A read that made no card counts for nothing, three times a photo.

select verdict from pg_temp.start('b', 'two');
select pg_temp.finish('b', 'model_error');
select is(pg_temp.answered('b', true), 'one', 'a read that failed is not done');
select is((select verdict from pg_temp.start('b', 'two')), 'started', 'and starts again');
select pg_temp.finish('b', 'no_cards');
select is((select verdict from pg_temp.start('b', 'two')), 'started', 'as after one of no cards');
select pg_temp.finish('b', 'invalid_output');
select is((select verdict from pg_temp.start('b', 'two')), 'reread_done', 'but not a fourth time');
select is(pg_temp.answered('b', false), 'hours23', 'nor is it offered');
select is(pg_temp.answered('b', true), 'one', 'though it was never read again');

-- The month's limit and the day's.

insert into private.rereads (usage_id, user_id, plan, provider, model, prompt_version_id,
    created_at, outcome, cards_returned, latency_ms)
  select p.usage_id, pg_temp.id_of('c'), 'pro', 'openrouter', 'vendor/model', 1, r.at, r.outcome,
    case r.outcome when 'ok' then 1 else 0 end, 1
  from photos as p, (
    select date_trunc('month', now(), 'Asia/Seoul') as at, 'ok' as outcome
      from generate_series(1, 9)
    union all select date_trunc('month', now(), 'Asia/Seoul') - interval '1 second', 'ok'
    union all select now(), 'model_error') as r
  where p.name = 'week';
select pg_temp.sign_in('c');
select results_eq($$select left_month from public.reread_allowance(array[pg_temp.set_of('other')])$$,
  $$values (1)$$, 'Pro has one left after 9 this month, last month''s and a failure aside');
reset role;
select is((select verdict from pg_temp.start('c', 'other')), 'started', 'the tenth starts');
select is(pg_temp.finish('c', 'no_cards'), 1, 'one that made no card leaves it');
select verdict from pg_temp.start('c', 'other');
select is(pg_temp.finish('c'), 0, 'and one that did takes it');
select pg_temp.photo('more', 'c');
select results_eq($$select verdict, reread_limit, period, reread_id from pg_temp.start('c', 'more')$$,
  $$values ('reread_limit', 10, 'month', null::bigint)$$, 'past the limit it is refused');
select is(pg_temp.answered('c', false), '', 'and nothing is offered');

update private.reread_terms as t set month_limit = s.month_limit from seeded as s
  where t.plan = 'free' and s.plan = t.plan;
-- The reads above were dated 151 s ago, which may be last month's.
update private.rereads set created_at = now() where user_id = pg_temp.id_of('b');
select results_eq($$select verdict, reread_limit, period from pg_temp.start('b', 'hours23')$$,
  $$values ('reread_limit', 1, 'month')$$,
  'Free as it starts reads one photo a month again, and a second is refused');
select is(pg_temp.answered('b', false), '', 'nor is a second offered');
update private.reread_terms set month_limit = null where plan = 'free';

select pg_temp.photo('a1', 'a');
select pg_temp.photo('a2', 'a');
select pg_temp.photo('a3', 'a');
select verdict from pg_temp.start('a', 'a1');
select is(pg_temp.finish('a'), null, '스페셜 has no month''s limit');
select verdict from pg_temp.start('a', 'a2');
select pg_temp.finish('a');
select results_eq($$select verdict, reread_limit, period from pg_temp.start('a', 'a3')$$,
  $$values ('reread_limit', 2, 'day')$$, 'but a day''s');
update private.rereads set created_at = date_trunc('day', now(), 'Asia/Seoul') - interval '1 second'
  where user_id = pg_temp.id_of('a');
select is(pg_temp.answered('a', false), 'a3', 'which the next day lets go');

-- The month's cost.

delete from private.rereads where user_id = pg_temp.id_of('b');
select verdict from pg_temp.start('b', 'one');
select pg_temp.finish('b', 'model_error', 6000);
select is(private.ai_cost_month(pg_temp.id_of('b')), 87::numeric,
  'a read is charged at its own model''s price, a failed one too');
select is(pg_temp.answered('b', false), 'hours23 one two', 'under the limit it is offered');
select verdict from pg_temp.start('b', 'one');
select pg_temp.finish('b', 'model_error', 8000);
select is(private.ai_cost_month(pg_temp.id_of('b')), 203::numeric, 'and the next is added');
create temp table began as select counts_from from private.ai_cost_settings;
update private.ai_cost_settings set counts_from = now() + interval '1 second';
select is(private.ai_cost_month(pg_temp.id_of('b')), 0::numeric,
  'none made before the counting began is');
update private.ai_cost_settings set counts_from = (select counts_from from began);
create temp table today as select count(*) as calls from private.rereads
  where model = 'anthropic/claude-sonnet-5.6' and created_at >= date_trunc('day', now(), 'UTC');
grant select on today to public;
select pg_temp.sign_in('a');
create temp table figure as select * from public.admin_assistant_cost();
select results_eq(
  $$select calls, output_tokens, cost_usd from public.admin_assistant_cost(1)
    where model = 'anthropic/claude-sonnet-5.6'$$,
  $$select calls, 14000::bigint, 0.14 from today$$,
  'an admin''s cost of the models has the reads too');
reset role;
select is((select sum(cost_usd) * 1450 from figure),
  (select sum(private.ai_cost_month(pg_temp.id_of(who))) from unnest(array['a', 'b', 'c']) as who),
  'and is what the users'' months cost together');
select is((select verdict from pg_temp.start('b', 'two')), 'month_limit',
  'past the month''s cost none starts');
select is(pg_temp.answered('b', false), '', 'nor is offered');
select results_eq($$select month_spent, allowed from public.begin_assistant_message(pg_temp.id_of('b'))$$,
  $$values (true, false)$$, 'nor does a message, whose month it is too');
delete from private.rereads where user_id = pg_temp.id_of('b');

-- The model, a message that runs, and the prices.

insert into private.assistant_messages (user_id, plan, configuration_id)
  select pg_temp.id_of('b'), 'free', l.configuration_id
  from private.assistant_configuration_labels as l where l.plan = 'free' and l.label = 'active';
select is((select verdict from pg_temp.start('b', 'two')), 'busy', 'none starts beside a message');
delete from private.assistant_messages;
select pg_temp.sign_in('a', '11 minutes');
select is(public.admin_set_reread_model('openrouter', 'vendor/priced'), 'reauth',
  'the model asks for a fresh sign-in');
reset role;
insert into private.model_prices (provider, model, input_usd, output_usd, search_usd, cache_read_usd)
  values ('openrouter', 'vendor/priced', 1, 1, 0, 0);
select pg_temp.sign_in('a');
select results_eq(
  $$select public.admin_set_reread_model(provider, model) from (values
    ('openrouter', 'bare'), ('openrouter', 'vendor/unpriced'),
    ('openrouter', 'anthropic/claude-sonnet-5.6'), ('openrouter', 'vendor/priced'))
      as asked (provider, model)$$,
  $$values ('bad_model'), ('unpriced'), ('unchanged'), ('set')$$, 'an admin sets one with a price');
select results_eq($$select model, priced, set_by_email from public.admin_reread_model()$$,
  $$values ('vendor/priced', true, 'admin@example.com')$$, 'and reads it');
reset role;
select is((select model from pg_temp.start('b', 'two')), 'vendor/priced', 'which then reads');
select pg_temp.finish('b', 'model_error');
delete from private.model_prices where model = 'vendor/priced';
select is((select verdict from pg_temp.start('b', 'two')), 'unavailable',
  'a model without a price reads nothing');
select is(pg_temp.answered('b', false), '', 'and nothing is offered');

-- The marks.

select results_eq($$select schedule, command from cron.job where jobname = 'purge-photo-marks'$$,
  $$values ('15 * * * *', 'select private.purge_photo_marks()')$$, 'a job deletes them each hour');
select private.purge_photo_marks();
select results_eq(
  $$select p.name from photos as p join private.photo_marks as m on m.usage_id = p.usage_id
    where p.name in ('one', 'hours23', 'hours24', 'week') order by p.name$$,
  $$values ('hours23'), ('one')$$, 'those a day old are gone and one of 23 hours stays');

-- No client reaches the tables or the service functions, and an account takes its rows with it.

select pg_temp.sign_in('b');
select throws_ok($$select * from private.photo_marks$$, '42501', null, 'a user reads no mark');
select throws_ok($$select public.mark_photo(1, null)$$, '42501', null, 'and keeps none');
select throws_ok($$select * from public.begin_reread(pg_temp.id_of('b'), null, null)$$, '42501',
  null, 'and begins no read itself');
select throws_ok($$select public.finish_reread(1, 'ok', 1, 1, 1, 1)$$, '42501', null, 'nor ends one');
select throws_ok($$select public.admin_set_reread_model('openrouter', 'vendor/priced')$$, '42501',
  null, 'nor sets the model');
reset role;
delete from auth.users where id = pg_temp.id_of('b');
select is(
  (select count(*) from private.rereads as r join photos as p on p.usage_id = r.usage_id
    where p.who = 'b' and r.user_id = pg_temp.id_of('b'))
  + (select count(*) from private.photo_marks as m join photos as p on p.usage_id = m.usage_id
    where p.who = 'b'), 0::bigint, 'an account deleted leaves no read and no mark');

-- The revert.

select private.revert_rereads();
select is((select count(*) from pg_proc as p join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.proname ~ '(reread|photo_mark|mark_photo)'
      and p.proname <> 'revert_rereads')
  + (select count(*) from pg_class where relname ~ '^(reread|photo_marks)')
  + (select count(*) from cron.job where jobname = 'purge-photo-marks'), 0::bigint,
  'the revert leaves no function, table or job');
select is(private.ai_cost_month(pg_temp.id_of('a')), 0::numeric, 'the month''s sum still runs');
select pg_temp.sign_in('a');
select lives_ok($$select * from public.admin_assistant_cost()$$, 'and so does the admin''s');
reset role;

select ok((select prosrc like '%reads_photo%' and prosrc not like '%rereads%' from pg_proc
  where proname = 'admin_assistant_cost'), 'which is as the migration before made it');

select * from finish();
rollback;
