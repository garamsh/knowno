-- What a user's AI may cost in a month (ADR 0314): one sum in won over the messages, the photo reads
-- and the refinements, each at its own model's price or, without one, at the settings', and none from
-- before the counting began; a month spent lets no message, refinement or photo read begin; the web
-- searches; one message and three photo reads at a time; the admin functions; and a revert that
-- changes no row of another table.
begin;
select plan(68);

-- A is an admin, so on 스페셜; B is on Free, C on Pro and D on Max.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000d', 'd@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', gen_random_uuid(), '1111')
  on conflict do nothing;
insert into private.user_plans (user_id, plan, version_id)
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid, plan,
    (private.plan_version_at(plan, now())).id
  from (values ('c', 'pro'), ('d', 'max')) as grants (who, plan);
delete from private.assistant_configuration_labels where label = 'test';
delete from private.model_prices;

-- Every plan answers with one model, reads photos with another and may search 3 times a message.
with c as (
  insert into private.assistant_configurations (plan, provider, model, prompt_version_id,
    web_search, max_searches, reasoning_effort, reading_provider, reading_model, reading_effort)
  select p, 'openrouter', 'vendor/talks', 1, true, 3, 'none', 'openrouter', 'vendor/reads', 'none'
  from unnest(array['free', 'pro', 'max', 'special']) as p
  returning id, plan
)
update private.assistant_configuration_labels as l set configuration_id = c.id
  from c where l.plan = c.plan and l.label = 'active';

create function pg_temp.id_of(who text) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;

create function pg_temp.sign_in(who text, ago integer default 0) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","amr":[{"method":"oauth","timestamp":%s}]}',
      pg_temp.id_of(who), floor(extract(epoch from now())) - ago), true);
end;
$$;

create function pg_temp.config_of(who text) returns bigint language sql stable as $$
  select l.configuration_id from private.assistant_configuration_labels as l
  join private.entitlement_of(pg_temp.id_of(who)) as e on e.plan = l.plan
  where l.label = 'active';
$$;

-- A recorded message of [who] at [at].
create function pg_temp.spend(who text, input integer, cached integer, output integer,
  searches integer default 0, at timestamptz default now(), outcome text default 'ok')
returns bigint language sql as $$
  insert into private.assistant_messages (user_id, plan, configuration_id, created_at, outcome,
    model_calls, input_tokens, output_tokens, reasoning_tokens, web_search_requests, latency_ms,
    cache_read_tokens)
  values (pg_temp.id_of(who), 'free', pg_temp.config_of(who), at, outcome, 1, input, output, 0,
    searches, 1, cached)
  returning id;
$$;

create function pg_temp.won(who text) returns numeric language sql as $$
  select round(private.ai_cost_month(pg_temp.id_of(who)), 3);
$$;

create function pg_temp.start(who text)
returns table (allowed boolean, month_spent boolean, busy boolean, web_search boolean,
  max_searches integer, message_id bigint)
language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  return query select b.allowed, b.month_spent, b.busy, b.web_search, b.max_searches, b.message_id
    from public.begin_assistant_message(pg_temp.id_of(who)) as b;
  perform set_config('role', 'none', true);
end;
$$;

create function pg_temp.refine(who text) returns text language plpgsql as $$
declare
  answered text;
begin
  perform set_config('role', 'service_role', true);
  select b.verdict into answered
    from public.begin_refinement(pg_temp.id_of(who), null, false) as b;
  perform set_config('role', 'none', true);
  return answered;
end;
$$;

-- Starts a job of [who] over [photos] photos.
create function pg_temp.job(who text, photos integer) returns text language plpgsql as $$
declare
  ids uuid[] := array(select gen_random_uuid() from generate_series(1, photos));
  answered text;
begin
  insert into storage.objects (bucket_id, name, owner_id)
    select 'assistant-photos', pg_temp.id_of(who) || '/' || p, pg_temp.id_of(who)::text
    from unnest(ids) as p;
  perform set_config('role', 'service_role', true);
  select s.outcome into answered from public.start_assistant_job(
    pg_temp.id_of(who), gen_random_uuid(), ids, '') as s;
  perform set_config('role', 'none', true);
  return answered;
end;
$$;

create function pg_temp.next_step() returns text language plpgsql as $$
declare
  answered text;
begin
  perform set_config('role', 'service_role', true);
  select n.outcome into answered from public.next_assistant_job_step() as n;
  perform set_config('role', 'none', true);
  return answered;
end;
$$;
grant execute on all functions in schema pg_temp to public;

select results_eq(
  $$select plan, monthly_krw, monthly_searches, message_searches from private.ai_cost_limits
    order by plan$$,
  $$values ('free', 200, 0, 1), ('max', null, 20, 1), ('pro', 1900, 20, 1),
    ('special', null, null, null)$$, 'each plan starts with its limits');
select results_eq(
  $$select plan, daily_tokens from private.assistant_token_budgets order by plan$$,
  $$values ('free', 200000::bigint), ('max', 6000000), ('pro', 2000000), ('special', 3000000)$$,
  'the daily budgets are as they were');

-- What was used before the counting began counts nowhere: 2,030 won, 30 searches and a photo read of
-- C, on Pro.

select pg_temp.spend('c', 0, 0, 1400000, 30, x.counts_from - interval '1 microsecond')
  from private.ai_cost_settings as x;
insert into private.assistant_job_steps (user_id, position, plan, configuration_id, outcome,
    input_tokens, output_tokens, reasoning_tokens, latency_ms, created_at)
  select pg_temp.id_of('c'), 1, 'pro', pg_temp.config_of('c'), 'ok', 0, 10000, 0, 1,
    x.counts_from - interval '1 microsecond' from private.ai_cost_settings as x;
select is(pg_temp.won('c'), 0::numeric, 'a call before the counting began costs nothing of the month');
select results_eq($$select allowed, month_spent, web_search from pg_temp.start('c')$$,
  $$values (true, false, true)$$, 'and holds back no message and no search');
delete from private.assistant_messages where outcome is null;
update private.ai_cost_settings set counts_from = counts_from - interval '1 microsecond';
select is(pg_temp.won('c'), 2653.500, 'control: calls at the moment it began are counted');
select results_eq($$select allowed, month_spent from pg_temp.start('c')$$, $$values (false, true)$$,
  'and hold the next message back');
delete from private.assistant_messages;
delete from private.assistant_job_steps;
-- A later month: the counting began in the one before.
update private.ai_cost_settings
  set counts_from = date_trunc('month', now(), 'Asia/Seoul') - interval '10 days';

-- The sum. 50,000 tokens sent new, 50,000 from the cache, 100,000 written and 2 searches.

select is(pg_temp.won('b'), 0::numeric, 'a user of no call has spent nothing');
create temp table call as select pg_temp.spend('b', 100000, 50000, 100000, 2) as id;
select is(pg_temp.won('b'), 201.550, 'a model without a price is charged at the settings');
insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd, starts_at)
  values ('openrouter', 'vendor/talks', 0.1, 0.5, 7, 0.01, now() + interval '1 minute');
select is(pg_temp.won('b'), 100.775, 'and at its first price once it has one');
insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd, starts_at)
  values ('openrouter', 'vendor/talks', 1, 5, 70, 0.1, now() + interval '2 minutes');
select is(pg_temp.won('b'), 100.775, 'which a later price leaves');
update private.assistant_messages set created_at = now() + interval '110 seconds'
  where id = (select id from call);
select is(pg_temp.won('b'), 100.775, 'as it does a call before it, however near');
update private.assistant_messages set created_at = now() + interval '3 minutes'
  where id = (select id from call);
select is(pg_temp.won('b'), 1007.750, 'a call after it is charged at the later price');
update private.assistant_messages set created_at = now(), outcome = 'model_error'
  where id = (select id from call);
select is(pg_temp.won('b'), 100.775, 'a call that failed is charged as one that did not');
update private.ai_cost_settings set krw_per_usd = 2900;
select is(pg_temp.won('b'), 201.550, 'the won follow the rate');
update private.ai_cost_settings set krw_per_usd = 1450;
update private.assistant_messages
  set created_at = date_trunc('month', now(), 'Asia/Seoul') where id = (select id from call);
select is(pg_temp.won('b'), 100.775, 'a call at the month''s first moment in Seoul counts');
update private.assistant_messages
  set created_at = date_trunc('month', now(), 'Asia/Seoul') - interval '1 microsecond'
  where id = (select id from call);
select is(pg_temp.won('b'), 0::numeric, 'and one just before it does not, after the counting began too');
select is(pg_temp.won('c'), 0::numeric, 'nor does another user''s');
update private.assistant_messages set created_at = now() where id = (select id from call);

insert into private.refinements (message_id, reads_photo) select id, false from call;
select is(pg_temp.won('b'), 100.775, 'a refinement costs what a message does');
update private.refinements set reads_photo = true;
select is(pg_temp.won('b'), 201.550, 'and one beside a photo is the reading model''s');
delete from private.refinements;
insert into private.assistant_job_steps (user_id, position, plan, configuration_id, outcome,
    input_tokens, output_tokens, reasoning_tokens, latency_ms)
  values (pg_temp.id_of('b'), 1, 'free', pg_temp.config_of('b'), 'ok', 0, 10000, 0, 1);
select is(pg_temp.won('b'), 115.275, 'a photo the chat read is added, at the reading model''s price');
insert into private.assistant_messages (user_id, plan, configuration_id)
  values (pg_temp.id_of('b'), 'free', pg_temp.config_of('b'));
select is(pg_temp.won('b'), 115.275, 'a message still running adds nothing');
delete from private.assistant_messages where outcome is null;
do $$
declare
  photo bigint;
begin
  select usage_id into photo from public.begin_extraction(pg_temp.id_of('b'));
  perform public.finish_extraction(photo, 'ok', 1, 1000, 5, 0, '{}'::text[]);
end;
$$;
select is((select count(*) from public.extraction_usage where user_id = pg_temp.id_of('b')), 1::bigint,
  'control: a photo was read by extract-cards');
select is(pg_temp.won('b'), 115.275, 'which its plan''s photo limit holds, not this sum');

-- What a month spent holds back. B has 115.275 of 200 won, and tokens of the day left.

update private.assistant_token_budgets set daily_tokens = null where plan = 'free';
update private.refinement_terms set open = true, notes = true;
select results_eq($$select allowed, month_spent from pg_temp.start('b')$$,
  $$values (true, false)$$, 'under the month''s limit a message begins');
select results_eq($$select allowed, busy from pg_temp.start('b')$$, $$values (false, true)$$,
  'no second one begins while it runs');
select is(pg_temp.refine('b'), 'busy', 'nor a refinement');
select is(pg_temp.job('b', 5), 'started', 'control: photos to read, sent meanwhile');
select is(pg_temp.next_step(), 'step', 'one is read');
select is(pg_temp.next_step(), 'step', 'and a second');
select is(pg_temp.next_step(), 'step', 'and a third beside it');
select is(pg_temp.next_step(), 'empty', 'but no fourth');
update private.assistant_messages set outcome = 'ok', model_calls = 1, input_tokens = 0,
    output_tokens = 116000, reasoning_tokens = 0, web_search_requests = 0, latency_ms = 1
  where user_id = pg_temp.id_of('b') and outcome is null;
select is(pg_temp.won('b'), 199.375, 'the message ends just under the limit');
select results_eq($$select allowed, month_spent from pg_temp.start('b')$$,
  $$values (true, false)$$, 'so another begins');
update private.assistant_messages set outcome = 'ok', model_calls = 1, input_tokens = 0,
    output_tokens = 1000, reasoning_tokens = 0, web_search_requests = 0, latency_ms = 1
  where user_id = pg_temp.id_of('b') and outcome is null;
create temp table counted as select count(*) as messages from private.assistant_messages;
select results_eq($$select allowed, month_spent, busy, message_id from pg_temp.start('b')$$,
  $$values (false, true, false, null::bigint)$$, 'past the limit none does');
select is(pg_temp.refine('b'), 'month_limit', 'nor a refinement, which names the month');
select is((select count(*) from private.assistant_messages), (select messages from counted),
  'and neither leaves a record');
update private.assistant_job_steps set outcome = 'ok', input_tokens = 0, output_tokens = 0,
  reasoning_tokens = 0, latency_ms = 1 where outcome is null;
update pgmq.q_assistant_photo_reads set vt = now() - interval '1 second';
select is(pg_temp.next_step(), 'empty', 'no photo left is read');
select is((select count(*) from private.assistant_job_photos where status = 'skipped'), 5::bigint,
  'each photo not read is skipped');
select pg_temp.spend(who, 0, 0, 1000000) from unnest(array['c', 'd', 'a']) as who;
select results_eq(
  $$select who, s.month_spent from unnest(array['c', 'd', 'a']) as who,
    lateral pg_temp.start(who) as s order by who$$,
  $$values ('a', false), ('c', false), ('d', false)$$, '725 won is under Pro''s limit');
delete from private.assistant_messages where outcome is null;
select pg_temp.spend(who, 0, 0, 2000000) from unnest(array['c', 'd', 'a']) as who;
select results_eq(
  $$select who, s.month_spent from unnest(array['c', 'd', 'a']) as who,
    lateral pg_temp.start(who) as s order by who$$,
  $$values ('a', false), ('c', true), ('d', false)$$,
  '2,175 won is over it, while Max and 스페셜 have none');
delete from private.assistant_messages;
delete from private.assistant_job_steps;

-- 스페셜's cap of the day, recorded when it holds a message back.

select results_eq(
  $$select token_budget, allowed from public.begin_assistant_message(pg_temp.id_of('a'))$$,
  $$values (null::bigint, true)$$, '스페셜 is told no budget under its cap');
delete from private.assistant_messages;
select pg_temp.spend('a', 0, 0, 3000000);
select results_eq(
  $$select token_budget, allowed from public.begin_assistant_message(pg_temp.id_of('a'))$$,
  $$values (3000000::bigint, false)$$, 'and is told it once it is reached');
select results_eq($$select allowed, month_spent from pg_temp.start('a')$$, $$values (false, false)$$,
  '스페셜 begins no message past its tokens of the day, which is no month spent');
select results_eq(
  $$select target_id, detail ->> 'kind', detail ->> 'cap' from private.admin_audit
    where action = 'safety_cap_reached'$$,
  $$values (pg_temp.id_of('a')::text, 'assistant_tokens', '3000000')$$, 'and it is recorded');
delete from private.assistant_messages;

-- Web searches.

select results_eq(
  $$select who, s.web_search, s.max_searches from unnest(array['a', 'b', 'c']) as who,
    lateral pg_temp.start(who) as s order by who$$,
  $$values ('a', true, 3), ('b', false, 3), ('c', true, 1)$$,
  '스페셜 searches as its configuration says, Free not at all and Pro once a message');
delete from private.assistant_messages;
select pg_temp.spend('c', 0, 0, 0, 19);
select results_eq($$select web_search from pg_temp.start('c')$$, $$values (true)$$,
  'the 20th search of the month is let through');
delete from private.assistant_messages where outcome is null;
select pg_temp.spend('c', 0, 0, 0, 1);
select results_eq($$select allowed, web_search from pg_temp.start('c')$$, $$values (true, false)$$,
  'and after it a message begins without search');
delete from private.assistant_messages;

-- Without the settings, which price every call and say when the counting began.

create temp table settings as select * from private.ai_cost_settings;
delete from private.ai_cost_settings;
select pg_temp.spend('d', 0, 0, 0, 20, date_trunc('month', now(), 'Asia/Seoul'));
select results_eq(
  $$select who, s.allowed, s.month_spent, s.web_search from unnest(array['a', 'c', 'd']) as who,
    lateral pg_temp.start(who) as s order by who$$,
  $$values ('a', true, false, true), ('c', false, true, true), ('d', true, false, false)$$,
  'a plan with a limit in won begins nothing, and the searches count from the 1st');
insert into private.ai_cost_settings select * from settings;
select results_eq($$select s.allowed, s.month_spent from pg_temp.start('c') as s$$,
  $$values (true, false)$$, 'and with them it begins again');
delete from private.assistant_messages;

-- The admin's figure of the same calls, of one user and every model priced: a message, one that
-- failed, a refinement of cards alone, one beside a photo and a photo of the chat.

insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd, starts_at) values
  ('openrouter', 'vendor/talks', 1, 5, 10, 0.1, now() - interval '1 hour'),
  ('openrouter', 'vendor/reads', 2, 20, 0, 0.5, now() - interval '1 hour');
select pg_temp.spend('b', 100000, 50000, 10000, 2);
select pg_temp.spend('b', 20000, 0, 0, 0, now(), 'model_error');
insert into private.refinements (message_id, reads_photo) values
  (pg_temp.spend('b', 30000, 10000, 4000), false), (pg_temp.spend('b', 40000, 10000, 6000), true);
insert into private.assistant_job_steps (user_id, position, plan, configuration_id, outcome,
    input_tokens, output_tokens, reasoning_tokens, latency_ms)
  values (pg_temp.id_of('b'), 1, 'free', pg_temp.config_of('b'), 'ok', 5000, 1000, 0, 1);
select pg_temp.sign_in('a');
create temp table figure as select * from public.admin_assistant_cost();
reset role;
select results_eq(
  $$select model, calls, input_tokens, output_tokens, cost_usd from figure
    where calls > 0 order by model$$,
  $$values ('vendor/reads', 2::bigint, 45000::bigint, 7000::bigint, 0.215),
    ('vendor/talks', 3::bigint, 150000::bigint, 14000::bigint, 0.186)$$,
  'the admin reads each call under the model that made it, a refinement beside a photo too');
select is((select sum(cost_usd) * 1450 from figure), private.ai_cost_month(pg_temp.id_of('b')),
  'and together they cost what the user''s month does');
delete from private.assistant_messages;
delete from private.assistant_job_steps;
delete from private.model_prices where model = 'vendor/reads';

-- The admin functions.

select pg_temp.sign_in('b');
select throws_ok($$select * from public.admin_ai_cost_limits()$$, '42501', null,
  'a user reads no limits');
select throws_ok($$select private.ai_cost_month(pg_temp.id_of('b'))$$, '42501', null,
  'nor the sum');
select throws_ok($$select public.admin_set_ai_cost_limits('free', null, null, null)$$, '42501', null,
  'nor sets one');
select throws_ok($$select public.admin_set_ai_cost_settings(1, 0, 0, 0, 0)$$, '42501', null,
  'nor the prices');
select throws_ok($$select * from public.admin_unpriced_models()$$, '42501', null,
  'nor asks which model has none');
select pg_temp.sign_in('a', 660);
select is(public.admin_set_ai_cost_limits('free', 250, 0, 1), 'reauth',
  'an admin who signed in over 10 minutes ago sets no limits');
select is(public.admin_set_ai_cost_settings(1500, 0.2, 1, 14, 0.02), 'reauth', 'nor the prices');
select is((select count(*) from public.admin_ai_cost_limits() where set_by_email is not null),
  0::bigint, 'and neither was changed');
select pg_temp.sign_in('a');
select results_eq(
  $$select public.admin_set_ai_cost_limits(plan, krw, month, message) from (values
    ('free', 250, 0, 1), ('free', 250, 0, 1), ('gold', 1, 1, 1), ('free', -1, 0, 1),
    ('free', 1, -1, 1), ('free', 1, 1, 11)) as asked (plan, krw, month, message)$$,
  $$values ('set'), ('unchanged'), ('bad_plan'), ('bad_limits'), ('bad_limits'), ('bad_limits')$$,
  'an admin sets a plan''s limits within their bounds');
select results_eq(
  $$select monthly_krw, set_by_email from public.admin_ai_cost_limits() where plan = 'free'$$,
  $$values (250, 'admin@example.com')$$, 'and reads them with who set them');
select results_eq(
  $$select public.admin_set_ai_cost_settings(krw, 0.2, output, 14, 0.02) from (values
    (1500, 1.0), (1500, 1.0), (0, 1.0), (1500, null), (1500, 10001)) as asked (krw, output)$$,
  $$values ('set'), ('unchanged'), ('bad_settings'), ('bad_settings'), ('bad_settings')$$,
  'and the rate and the prices');
select results_eq($$select krw_per_usd, output_usd from public.admin_ai_cost_settings()$$,
  $$values (1500::numeric, 1.00)$$, 'which it reads');
select results_eq($$select * from public.admin_unpriced_models()$$,
  $$values ('openrouter', 'vendor/reads', array['free', 'max', 'pro', 'special'])$$,
  'the reading model has no price, and the one that has is not named');
select is((select counts_from from public.admin_ai_cost_settings()),
  date_trunc('month', now(), 'Asia/Seoul') - interval '10 days', 'with when the counting began');
reset role;
select results_eq(
  $$select action, detail ->> 'monthly_krw_before', detail ->> 'krw_per_usd_before'
    from private.admin_audit order by id desc limit 2$$,
  $$values ('set_ai_cost_settings', null, '1450'), ('set_ai_cost_limits', '200', null)$$,
  'each change once in the audit log, with what was before');

-- The revert undoes what the migration did, so the rows that differ over it are those it changed.

create function pg_temp.rows_of() returns table (place text, held jsonb) language plpgsql as $$
declare
  one record;
begin
  for one in select c.oid::regclass as name from pg_class as c
      where c.relkind = 'r' and c.relnamespace in ('public'::regnamespace, 'private'::regnamespace)
        and c.relname not like 'ai\_cost\_%' loop
    return query execute format('select %L::text, to_jsonb(t) from %s as t', one.name, one.name);
  end loop;
end;
$$;
create temp table before as select * from pg_temp.rows_of();
select private.revert_ai_cost_limits();
select is_empty(
  $$(select place, held ->> 'plan', held ->> 'daily_tokens' from
      (select * from before except all select * from pg_temp.rows_of()) as gone)
    union all (select place, held ->> 'plan', held ->> 'daily_tokens' from
      (select * from pg_temp.rows_of() except all select * from before) as came)$$,
  'the revert changes no row of another table');

select ok((select prosrc not like '%reads_photo%' from pg_proc where proname = 'admin_assistant_cost'),
  'and the admin''s figure is as it was');

select * from finish();
rollback;
