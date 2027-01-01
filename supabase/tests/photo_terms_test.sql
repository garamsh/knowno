-- What may be picked at once, and how far a month's photos are read on (ADR 0316): each plan's terms
-- answered beside its limit, PDF closed at first; the tokens recorded; the won they cost, past which
-- a photo is read on no further while a first read still begins; the admin functions; photos sent
-- before any is answered; and the revert.
begin;
select plan(33);

-- A is an admin, so on 스페셜; B is on Free and C on Pro, each with one plan version from before.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', gen_random_uuid(), '1111')
  on conflict do nothing;
delete from private.plan_versions where plan in ('free', 'pro');
insert into private.plan_versions (plan, quota, amount, starts_at) values
  ('free', 'monthly', 3, now() - interval '100 days'),
  ('pro', 'monthly', 100, now() - interval '100 days');
insert into private.user_plans (user_id, plan, version_id)
  select '00000000-0000-4000-8000-00000000000c', 'pro', id from private.plan_versions
  where plan = 'pro';
delete from private.ai_configuration_labels where label = 'test';
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
  select p, 'openrouter', 'vendor/reads', 1 from unnest(array['free', 'pro', 'special']) as p
  returning id, plan
)
update private.ai_configuration_labels as l set configuration_id = c.id
  from c where l.plan = c.plan and l.label = 'active';
delete from private.model_prices;
insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd, starts_at)
  values ('openrouter', 'vendor/reads', 1, 5, 0, 0.1, now() - interval '1 day');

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

-- Begins a photo of [who], as the function does: its usage id, null when it was refused.
create function pg_temp.start(who text) returns bigint language plpgsql as $$
declare
  usage bigint;
begin
  perform set_config('role', 'service_role', true);
  select b.usage_id into usage from public.begin_extraction(pg_temp.id_of(who)) as b;
  perform set_config('role', 'none', true);
  return usage;
end;
$$;

create function pg_temp.finish(usage bigint, outcome text, input integer, output integer,
  cached integer default 0) returns void language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  perform public.finish_extraction(usage, outcome, 1, 1000, (outcome = 'ok')::integer, 0,
    case when outcome in ('ok', 'no_cards') then '{}' else array[outcome] end,
    input_tokens => finish.input, output_tokens => finish.output,
    cache_read_tokens => finish.cached);
  perform set_config('role', 'none', true);
end;
$$;

create function pg_temp.won(who text) returns numeric language sql as $$
  select round(private.photo_cost_month(pg_temp.id_of(who)), 3);
$$;

create function pg_temp.reads_on(who text) returns boolean language plpgsql as $$
declare
  answered boolean;
begin
  perform set_config('role', 'service_role', true);
  select public.photo_read_on(pg_temp.id_of(who)) into answered;
  perform set_config('role', 'none', true);
  return answered;
end;
$$;
grant execute on all functions in schema pg_temp to public;

-- What a client asks before the user picks.

select results_eq(
  $$select plan, pick_photos, pick_pdf_pages, pdf_max_mb, pdf_open, read_on_krw
    from private.photo_terms order by plan$$,
  $$values ('free', 1, 1, 10, false, 1000), ('max', 10, 20, 20, false, null),
    ('pro', 10, 20, 20, false, 1000), ('special', 10, 20, 20, false, null)$$,
  'each plan starts with its terms, PDF closed');
select pg_temp.sign_in('b');
select results_eq('select * from public.extraction_allowance()',
  $$values (3, 'month', 0, 1, 1, 10, false)$$, 'a Free user reads its limit and its own terms');
select pg_temp.sign_in('c');
select results_eq('select * from public.extraction_allowance()',
  $$values (100, 'month', 0, 10, 20, 20, false)$$, 'a Pro user Pro''s');
select pg_temp.sign_in('a');
select results_eq('select * from public.extraction_allowance()',
  $$values (null::integer, 'day', 0, 10, 20, 20, true)$$,
  'an admin picks as many as Pro, a PDF too while the terms hold it closed');
reset role;
savepoint terms;
delete from private.photo_terms;
select pg_temp.sign_in('b');
select results_eq('select * from public.extraction_allowance()',
  $$values (3, 'month', 0, null::integer, null::integer, null::integer, null::boolean)$$,
  'a plan whose terms are missing still answers its limit');
rollback to savepoint terms;

-- The tokens and what they cost.

create temp table read as select pg_temp.start('c') as id;
select is(pg_temp.won('c'), 0::numeric, 'a photo being read has cost nothing');
select pg_temp.finish(id, 'ok', 100000, 100000, 50000) from read;
select results_eq(
  $$select input_tokens, output_tokens, cache_read_tokens from private.extraction_calls
    where usage_id = (select id from read)$$,
  $$values (100000, 100000, 50000)$$, 'a photo''s tokens are recorded');
select is(pg_temp.won('c'), 804.750, 'and priced, what the cache held at its own price');
select public.record_resumed_extraction((select id from read), 1, 3, false,
  input_tokens => 100000, output_tokens => 0, cache_read_tokens => 0);
select is(pg_temp.won('c'), 949.750, 'what read it on is added');
select ok(pg_temp.reads_on('c'), 'under the plan''s 1,000 won a photo is read on');
select is(round(private.ai_cost_month(pg_temp.id_of('c')), 3), 0::numeric,
  'the photos are no part of the assistant''s month');
create temp table failed as select pg_temp.start('c') as id;
select pg_temp.finish(id, 'model_error', 0, 7000) from failed;
select is(pg_temp.won('c'), 1000.500, 'a photo that failed cost what it used');
select ok(not pg_temp.reads_on('c'), 'and past the 1,000 won none is read on');
select isnt(pg_temp.start('c'), null, 'while a new photo is still read');
select ok(pg_temp.reads_on('b'), 'and another user''s is read on');

-- A page read no further for that is recorded so, from the first read or from a cursor.

select results_eq(
  $$select c.stopped from private.extraction_calls as c where c.usage_id = (select id from read)$$,
  $$values (false)$$, 'a page read on is not recorded as stopped');
select public.record_resumed_extraction((select id from read), 0, 0, true, stopped => true);
create temp table held as select pg_temp.start('c') as id;
select public.finish_extraction((select id from held), 'ok', 1, 1000, 1, 0, '{}', true, 0,
  stopped => true);
select results_eq(
  $$select c.usage_id from private.extraction_calls as c where c.stopped order by 1$$,
  $$select id from read union all select id from held order by 1$$,
  'and one read no further is, from its first read or from a cursor');

update private.photo_terms set read_on_krw = null where plan = 'pro';
select ok(pg_temp.reads_on('c'), 'no won a month is no limit');
update private.photo_terms set read_on_krw = 1000 where plan = 'pro';
delete from private.model_prices;
update private.ai_cost_settings set output_usd = 50;
select is(pg_temp.won('c'), 200000 * 0.20 / 1000000 * 1450 - 50000 * 0.18 / 1000000 * 1450
  + 107000 * 50.0 / 1000000 * 1450, 'a model without a price is charged at the settings');
update public.extraction_usage
  set created_at = date_trunc('month', now(), 'Asia/Seoul') - interval '1 microsecond'
  where user_id = pg_temp.id_of('c');
select ok(pg_temp.reads_on('c'), 'and last month''s photos cost this month nothing');

-- The admin functions.

select pg_temp.sign_in('b');
select throws_ok('select * from public.admin_photo_terms()', '42501', null,
  'a user reads no plan''s terms');
select throws_ok($$select public.admin_set_photo_terms('free', 9, 9, 9, true, null)$$, '42501', null,
  'nor sets them');
select throws_ok($$select public.photo_read_on(pg_temp.id_of('b'))$$, '42501', null,
  'nor asks what the photos cost');
select pg_temp.sign_in('a', 660);
select is(public.admin_set_photo_terms('free', 9, 9, 9, true, null), 'reauth',
  'an admin who signed in over 10 minutes ago sets none');
select pg_temp.sign_in('a');
select results_eq(
  $$select public.admin_set_photo_terms(plan, photos, pages, mb, open, krw) from (values
    ('free', 1, 3, 10, true, 500), ('free', 1, 3, 10, true, 500), ('gold', 1, 1, 1, true, 1),
    ('free', 0, 3, 10, true, 500), ('free', 51, 3, 10, true, 500), ('free', null, 3, 10, true, 500),
    ('free', 1, 0, 10, true, 500), ('free', 1, 51, 10, true, 500), ('free', 1, null, 10, true, 500),
    ('free', 1, 3, 0, true, 500), ('free', 1, 3, 101, true, 500), ('free', 1, 3, null, true, 500),
    ('free', 1, 3, 10, null, 500), ('free', 1, 3, 10, true, -1)
    ) as asked (plan, photos, pages, mb, open, krw)$$,
  $$select 'set' union all select 'unchanged' union all select 'bad_plan'
    union all select 'bad_terms' from generate_series(1, 11)$$,
  'an admin sets a plan''s terms within their bounds');
select results_eq(
  $$select pick_pdf_pages, pdf_open, read_on_krw, set_by_email from public.admin_photo_terms()
    where plan = 'free'$$,
  $$values (3, true, 500, 'admin@example.com')$$, 'and reads them with who set them');
select pg_temp.sign_in('b');
select results_eq('select pick_pdf_pages, pdf_open from public.extraction_allowance()',
  $$values (3, true)$$, 'which the plan''s users read at once');
reset role;
select results_eq(
  $$select action, detail ->> 'pdf_open_before', detail ->> 'pick_pdf_pages_before'
    from private.admin_audit where action = 'set_photo_terms'$$,
  $$values ('set_photo_terms', 'false', '1')$$, 'the change is in the audit log once');

-- Photos sent before any of them is answered: each that began holds its place, and one given back
-- frees it. B has 3 a month.

select results_eq(
  $$select count(pg_temp.start('b')) from generate_series(1, 8)$$, $$values (3::bigint)$$,
  'of eight photos sent together three begin');
create temp table begun as select id from public.extraction_usage
  where user_id = pg_temp.id_of('b') order by id;
select pg_temp.finish(id, 'no_cards', 10, 10) from (select id from begun order by id limit 1) as f;
select results_eq(
  $$select count(pg_temp.start('b')) from generate_series(1, 8)$$, $$values (1::bigint)$$,
  'one that made no card lets one more begin, and no other');

-- The revert.

select lives_ok('select private.revert_photo_terms()', 'the revert runs');
select results_eq(
  $$select (select count(*) from information_schema.columns
      where table_schema = 'private' and table_name = 'extraction_calls'
        and (column_name like '%\_tokens' or column_name = 'stopped')),
    to_regclass('private.photo_terms') is null,
    (select array_agg((p.proname || '/' || p.pronargs) collate "default" order by p.proname) from pg_proc as p
      where p.proname in ('finish_extraction', 'record_resumed_extraction', 'extraction_allowance',
        'photo_read_on', 'admin_photo_terms'))$$,
  $$values (0::bigint, true,
    array['extraction_allowance/0', 'finish_extraction/10', 'record_resumed_extraction/5'])$$,
  'the columns and the terms are gone and the three functions as they were');
select pg_temp.sign_in('b');
select results_eq('select * from public.extraction_allowance()', $$values (3, 'month', 3)$$,
  'the allowance too');
reset role;

select * from finish();
rollback;
