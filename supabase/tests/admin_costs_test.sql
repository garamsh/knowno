-- The admin area's cost figures (ADR 0296): each function refuses a signed-in user who is not an
-- admin and anon, a price is appended after a recent sign-in, a call is costed at the price of
-- its time, input read from the cache at its own price, a photo read under the reading model,
-- and a model without a price has no cost.
begin;
select plan(23);

delete from private.admin_audit;
delete from private.model_prices;
delete from private.assistant_messages;
delete from private.assistant_job_steps;
delete from private.triage_spend;

create function pg_temp.id(who text) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;
grant execute on function pg_temp.id(text) to public;

insert into auth.users (id, email) values
  (pg_temp.id('a'), 'admin@example.com'), (pg_temp.id('b'), 'bora@example.com');
insert into private.admins (user_id) values (pg_temp.id('a'));

insert into private.assistant_prompts (text, note) values ('p', 'n') returning id \gset prompt_
insert into private.assistant_configurations
  (plan, provider, model, prompt_version_id, web_search, max_searches, reasoning_effort)
values ('free', 'openai', 'priced-model', :prompt_id, false, 1, 'none') returning id \gset priced_
insert into private.assistant_configurations
  (plan, provider, model, prompt_version_id, web_search, max_searches, reasoning_effort)
values ('pro', 'openai', 'unpriced-model', :prompt_id, false, 1, 'none') returning id \gset unpriced_

-- A price from two days ago and a later one from a day ago: a call three days ago is costed at
-- the first, one now at the second.
insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd, starts_at)
values ('openai', 'priced-model', 1, 2, 10, 0.5, now() - interval '2 days'),
  ('openai', 'priced-model', 3, 4, 20, 1, now() - interval '1 day'),
  ('anthropic', 'reading-model', 5, 10, 0, 0.5, now() - interval '1 day');

insert into private.assistant_messages (user_id, plan, configuration_id, created_at, outcome,
  model_calls, input_tokens, output_tokens, reasoning_tokens, web_search_requests, latency_ms)
values
  (pg_temp.id('b'), 'free', :priced_id, now() - interval '3 days', 'ok', 2, 1000000, 500000, 9, 1, 1),
  (pg_temp.id('b'), 'free', :priced_id, now(), 'ok', 1, 1000000, 1000000, 9, 2, 1),
  (pg_temp.id('b'), 'pro', :unpriced_id, now(), 'ok', 1, 70, 30, 0, 0, 1);
insert into private.assistant_messages (user_id, plan, configuration_id)
values (pg_temp.id('b'), 'free', :priced_id);
insert into private.assistant_job_steps (user_id, position, plan, configuration_id, outcome,
  input_tokens, output_tokens, reasoning_tokens, latency_ms)
values (pg_temp.id('b'), 1, 'free', :priced_id, 'ok', 2000000, 0, 0, 1);

insert into private.triage_spend
  (content_hash, tier, provider, model, tokens_in, tokens_out, cost_usd, estimated, created_at)
values ('h', 'cheap', 'openai', 'm', 1, 1, 0.25, false, now()),
  ('h', 'cheap', 'openai', 'm', 1, 1, 9, false, now() - interval '100 days');

create function pg_temp.sign_in(who text, ago integer default 0) returns void language plpgsql as $$
begin
  if who is null then
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  else
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claims', format(
      '{"sub":"%s","role":"authenticated","amr":[{"method":"oauth","timestamp":%s}]}',
      pg_temp.id(who), floor(extract(epoch from now())) - ago), true);
  end if;
end;
$$;
grant execute on function pg_temp.sign_in(text, integer) to public;

select pg_temp.sign_in('b');
select throws_ok('select * from public.admin_assistant_cost()', '42501', null,
  'a user who is not an admin reads no assistant cost');
select throws_ok('select public.admin_triage_cost()', '42501', null,
  'nor the triage cost');
select throws_ok($$ select public.admin_set_model_price('openai', 'm', 1, 1, 1, 1) $$, '42501', null,
  'nor sets a price');
select pg_temp.sign_in(null);
select throws_ok('select * from public.admin_assistant_cost()', '42501', null,
  'anon reads no assistant cost');
select throws_ok('select public.admin_triage_cost()', '42501', null, 'nor the triage cost');
select throws_ok($$ select public.admin_set_model_price('openai', 'm', 1, 1, 1, 1) $$, '42501', null,
  'nor sets a price');

select pg_temp.sign_in('a');
-- Three days ago: 1 + 1 + 0.01. Now: 3 + 4 + 0.04. The photo read now: 6. The unfinished one: 0.
select results_eq(
  $$ select calls, input_tokens, output_tokens, web_searches, cost_usd
    from public.admin_assistant_cost(90) where model = 'priced-model' $$,
  $$ values (4::bigint, 4000000::bigint, 1500000::bigint, 3::bigint, 15.05::numeric) $$,
  'each call is costed at the price of its time, reasoning counted within output');
select results_eq(
  $$ select calls, input_tokens, output_tokens, cost_usd, input_usd
    from public.admin_assistant_cost(90) where model = 'unpriced-model' $$,
  $$ values (1::bigint, 70::bigint, 30::bigint, null::numeric, null::numeric) $$,
  'a model without a price shows its tokens and no cost');
select results_eq(
  $$ select cost_usd, input_usd from public.admin_assistant_cost(1)
    where model = 'priced-model' $$,
  $$ values (13.04::numeric, 3::numeric) $$,
  'the days limit the calls, and the price answered is the latest');
select is(public.admin_triage_cost(90), 0.25, 'triage answers what its ledger holds in range');

select pg_temp.sign_in('a', 700);
select is(public.admin_set_model_price('openai', 'unpriced-model', 1, 1, 1, 1), 'reauth',
  'an old sign-in sets no price');
select pg_temp.sign_in('a');
select is(public.admin_set_model_price('openai', 'bad model', 1, 1, 1, 1), 'bad_model',
  'a model name the provider cannot have is refused');
select is(public.admin_set_model_price('openai', 'unpriced-model', -1, 1, 1, 1), 'bad_price',
  'a negative price is refused');
select is(public.admin_set_model_price('openai', 'unpriced-model', 1, null, 1, 1), 'bad_price',
  'a missing price is refused');
select is(public.admin_set_model_price('openai', 'unpriced-model', 1000000, 1, 1, 1), 'bad_price',
  'a price above the bound is refused');
select is(public.admin_set_model_price('openai', 'unpriced-model', 1, 1, 1, null), 'bad_price',
  'so is a missing cache-read price');
select is(public.admin_set_model_price('openai', 'unpriced-model', 10, 20, 0, 1), 'saved',
  'an admin sets a price');
select is(public.admin_set_model_price('openai', 'unpriced-model', 10, 20, 0, 1), 'unchanged',
  'the same price again is not appended');
select is(
  (select cost_usd from public.admin_assistant_cost(90) where model = 'unpriced-model'),
  0.0013, 'a first price covers the calls made before it');

-- A configuration that reads photos with another model: its read is costed as that model, the
-- 600000 read from the cache at the cache-read price: 2 + 0.3 + 1. Its message stays its own.
reset role;
insert into private.assistant_configurations
  (plan, provider, model, prompt_version_id, web_search, max_searches, reasoning_effort,
    reading_provider, reading_model, reading_effort)
values ('free', 'openai', 'priced-model', :prompt_id, false, 1, 'none',
  'anthropic', 'reading-model', 'low') returning id \gset reads_
insert into private.assistant_job_steps (user_id, position, plan, configuration_id, outcome,
  input_tokens, output_tokens, reasoning_tokens, cache_read_tokens, latency_ms)
values (pg_temp.id('b'), 2, 'free', :reads_id, 'ok', 1000000, 100000, 0, 600000, 1);
select pg_temp.sign_in('a');
select results_eq(
  $$ select calls, input_tokens, cache_read_tokens, cost_usd, cache_read_usd
    from public.admin_assistant_cost(90) where model = 'reading-model' $$,
  $$ values (1::bigint, 1000000::bigint, 600000::bigint, 3.3::numeric, 0.5::numeric) $$,
  'a photo read is costed under the reading model, its cached input at the cache-read price');

reset role;
select results_eq(
  $$ select action, target_id from private.admin_audit $$,
  $$ values ('set_model_price', 'openai:unpriced-model') $$,
  'only the saved price is recorded');

select lives_ok($$select private.revert_admin_costs()$$, 'the revert runs');
select is((select count(*) from pg_proc as p join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private')
      and p.proname in ('admin_set_model_price', 'admin_assistant_cost', 'admin_triage_cost',
        'cost_since')) + (select count(*) from pg_class where relname = 'model_prices'),
  0::bigint, 'and leaves no function or price table');

select * from finish();
rollback;
