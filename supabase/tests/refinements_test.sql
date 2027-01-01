-- Refining cards (ADR 0310): closed for every plan until an admin opens it; a set named by the
-- server for a photo that made cards, for its own user and 7 days; a refinement recorded as a
-- message of the assistant and counted against its sets only once it changed a card; the terms,
-- the allowance, the privileges and the revert.
begin;
select plan(60);

-- A is an admin, B and C are on Free, D on Max, whose terms a test account is given.
insert into auth.users (id, email, created_at) values
  ('00000000-0000-4000-8000-00000000000a', 'admin@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com', now() - interval '90 days'),
  ('00000000-0000-4000-8000-00000000000d', 'd@example.com', now() - interval '90 days');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', vault.create_secret('sk-or-test-key-0000'), '0000');
delete from private.assistant_configuration_labels where label = 'test';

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
grant execute on function pg_temp.id_of(text), pg_temp.sign_in(text, integer) to public;

-- A photo of [who] taken [age] ago whose call ended as [outcome], and its usage row.
create function pg_temp.photo(who text, outcome text, age interval default '0') returns bigint
language plpgsql as $$
declare
  usage bigint;
begin
  insert into public.extraction_usage (user_id, created_at)
    values (pg_temp.id_of(who), now() - age) returning id into usage;
  insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
    values (usage, 'free', 'openrouter', 'vendor/model', 1);
  if photo.outcome is not null then
    perform public.finish_extraction(usage, photo.outcome, 1, 1000,
      case photo.outcome when 'ok' then 5 else 0 end, 0,
      case photo.outcome when 'model_error' then array['model_error'] else '{}'::text[] end);
  end if;
  return usage;
end;
$$;

create temp table sets (name text primary key, usage_id bigint, id uuid);
grant select on sets to public;
create function pg_temp.set_of(name text) returns uuid language sql stable as $$
  select s.id from sets as s where s.name = set_of.name;
$$;
grant execute on function pg_temp.set_of(text) to public;

-- What the function gets for a refinement of [sets], as service_role.
create function pg_temp.start(who text, sets uuid[], reads_photo boolean default false)
returns table (verdict text, plan text, set_limit integer, used integer, message_id bigint,
  provider text, model text, reasoning_effort text)
language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  return query select b.verdict, b.plan, b.set_limit, b.used, b.message_id, b.provider, b.model,
    b.reasoning_effort from public.begin_refinement(pg_temp.id_of(who), sets, reads_photo) as b;
  perform set_config('role', 'none', true);
end;
$$;

-- Ends the last refinement of [who].
create function pg_temp.finish(who text, changed boolean, outcome text default 'ok')
returns void language plpgsql as $$
declare
  last bigint := (select max(m.id) from private.assistant_messages as m
    where m.user_id = pg_temp.id_of(who));
begin
  perform set_config('role', 'service_role', true);
  perform public.finish_refinement(last, changed, outcome, 1, 1000, 200, 0, 9000, 300, 0);
  perform set_config('role', 'none', true);
end;
$$;

-- Begins and ends one refinement of [sets] that changed a card, answering its verdict.
create function pg_temp.refine(who text, sets uuid[]) returns text language plpgsql as $$
declare
  answered text := (select s.verdict from pg_temp.start(who, sets) as s);
begin
  if answered = 'started' then
    perform pg_temp.finish(who, true);
  end if;
  return answered;
end;
$$;

-- The seed: closed for everyone.

select results_eq(
  $$select plan, open, set_limit, notes from private.refinement_terms
    order by array_position(array['free', 'pro', 'max', 'special'], plan)$$,
  $$values ('free', false, 10, false), ('pro', false, null::integer, false),
    ('max', false, null, false), ('special', false, null, false)$$,
  'refining is closed for every plan, and Free''s sets have 10 refinements once it opens');

-- Sets.

insert into sets (name, usage_id) values
  ('one', pg_temp.photo('b', 'ok')), ('two', pg_temp.photo('b', 'ok')),
  ('empty', pg_temp.photo('b', 'no_cards')), ('failed', pg_temp.photo('b', 'model_error')),
  ('unfinished', pg_temp.photo('b', null)), ('returned', pg_temp.photo('b', 'ok')),
  ('late', pg_temp.photo('b', 'ok')), ('old', pg_temp.photo('b', 'ok', '7 days 1 minute')),
  ('recent', pg_temp.photo('b', 'ok', '6 days 23 hours')),
  ('other', pg_temp.photo('c', 'ok')), ('max', pg_temp.photo('d', 'ok'));
select public.give_back_extraction((select usage_id from sets where name = 'returned'));
update sets set id = public.open_card_set(usage_id);
select results_eq(
  $$select name from sets where id is null order by name$$,
  $$values ('empty'), ('failed'), ('returned'), ('unfinished')$$,
  'a photo that made no cards, has no outcome or was given back has no set, and every other has');
select is((select count(distinct id) from sets where id is not null), 7::bigint,
  'each set has an id of its own');
select is(public.open_card_set((select usage_id from sets where name = 'one')),
  pg_temp.set_of('one'), 'a photo read on keeps its set');

-- Closed.

select is((select verdict from pg_temp.start('b', array[pg_temp.set_of('one')])), 'not_open',
  'a set is not refined while refining is closed');
select is((select verdict from pg_temp.start('b', null)), 'not_open', 'nor is a note');
select is((select count(*) from private.assistant_messages), 0::bigint,
  'and no message is recorded');
select pg_temp.sign_in('b');
select results_eq($$select * from public.refinement_allowance()$$,
  $$values (false, false, 10, null::integer)$$, 'the allowance says it is closed');
reset role;

-- The terms, set by an admin alone.

select pg_temp.sign_in('b');
select throws_ok($$select public.admin_set_refinement_terms('free', true, 10, false)$$, '42501',
  null, 'a user who is no admin sets no terms');
select throws_ok($$select * from public.admin_refinement_terms()$$, '42501', null, 'nor reads them');
select pg_temp.sign_in('a', 660);
select is(public.admin_set_refinement_terms('max', true, null, true), 'reauth',
  'an admin who signed in over 10 minutes ago sets none');
select pg_temp.sign_in('a');
select is(public.admin_set_refinement_terms('gold', true, 10, false), 'bad_plan',
  'a plan with no terms is refused');
select is(public.admin_set_refinement_terms('free', true, 1001, false), 'bad_terms',
  'a limit over 1000 is refused');
select is(public.admin_set_refinement_terms('free', true, -1, false), 'bad_terms',
  'and one under 0');
select is(public.admin_set_refinement_terms('free', null, 10, false), 'bad_terms',
  'and a switch left null');
select is(public.admin_set_refinement_terms('free', false, 10, true), 'bad_terms',
  'and notes open while refining is closed');
select is(public.admin_set_refinement_terms('free', false, 10, false), 'unchanged',
  'the terms a plan has change nothing');
select is(public.admin_set_refinement_terms('max', true, null, true), 'set', 'Max is opened');
reset role;
select is((select count(*) from private.admin_audit where action = 'set_refinement_terms'),
  1::bigint, 'only what was set is recorded');
select is((select detail from private.admin_audit where action = 'set_refinement_terms'),
  '{"open": true, "open_before": false, "set_limit": null, "set_limit_before": null,
    "notes": true, "notes_before": false}'::jsonb, 'with the terms before');

-- Max alone open reaches an account an admin gave Max, and neither Free nor an admin.

select pg_temp.sign_in('a');
select is(public.admin_grant_plan(pg_temp.id_of('d'), 'max', now() + interval '10 days'),
  'granted', 'a test account is given Max');
reset role;
select is(pg_temp.refine('d', array[pg_temp.set_of('max')]), 'started', 'it refines a set');
select is(pg_temp.refine('d', null), 'started', 'and a note');
select is(pg_temp.refine('b', array[pg_temp.set_of('one')]), 'not_open', 'Free stays closed');
select is(pg_temp.refine('a', null), 'started', 'and an admin, on 스페셜, refines whatever the terms say');

-- Free opened, with 3 a set.

select pg_temp.sign_in('a');
select is(public.admin_set_refinement_terms('free', true, 3, false), 'set', 'Free is opened');
select results_eq(
  $$select plan, open, set_limit, notes, set_by_email from public.admin_refinement_terms()$$,
  $$values ('free', true, 3, false, 'admin@example.com'),
    ('pro', false, null::integer, false, null), ('max', true, null, true, 'admin@example.com'),
    ('special', false, null, false, null)$$, 'an admin reads the terms and who set them');
reset role;
select is((select verdict from pg_temp.start('b', null)), 'plan_required',
  'Free refines no note');
select results_eq(
  $$select name from sets where name in ('one', 'late', 'old', 'recent', 'other')
      and (select verdict from pg_temp.start('b', array[sets.id])) = 'set_not_found'
    order by name$$,
  $$values ('old'), ('other')$$,
  'a set over 7 days old and another user''s are not found, and a fresh one is');
delete from private.assistant_messages where user_id = pg_temp.id_of('b');
select is((select verdict from pg_temp.start('b',
    array[pg_temp.set_of('one'), pg_temp.set_of('other')])), 'set_not_found',
  'nor are they beside a set that is');
select is((select verdict from pg_temp.start('b', array[gen_random_uuid()])), 'set_not_found',
  'nor is an id no set has');
select is((select verdict from pg_temp.start('b', '{}')), 'set_not_found', 'nor an empty list');
select is((select verdict from pg_temp.start('b', array[null]::uuid[])), 'set_not_found',
  'nor a null in one');
select public.give_back_extraction((select usage_id from sets where name = 'late'));
select is((select verdict from pg_temp.start('b', array[pg_temp.set_of('late')])),
  'set_not_found', 'nor a set whose photo was given back after it was named');

-- What counts.

select results_eq(
  $$select verdict, plan, set_limit, used from pg_temp.start('b', array[pg_temp.set_of('one')])$$,
  $$values ('started', 'free', 3, 0)$$, 'a refinement of a set starts');
select is((select verdict from pg_temp.start('b', array[pg_temp.set_of('two')])), 'busy',
  'one at a time');
select pg_temp.finish('b', false);
select is(private.refinements_used(pg_temp.id_of('b'), array[pg_temp.set_of('one')]), 0,
  'one that changed nothing is not counted');
select is(private.assistant_tokens_today(pg_temp.id_of('b')), 930::bigint,
  'but is charged to the day''s tokens as a message is');
select throws_ok($$select public.finish_refinement(
    (select max(id) from private.assistant_messages where user_id = pg_temp.id_of('b')),
    true, 'ok', 1, 1, 1, 0, 1, 0, 0)$$, 'P0002', null, 'a refinement ends once');
select verdict from pg_temp.start('b', array[pg_temp.set_of('one')]);
select pg_temp.finish('b', false, 'model_error');
select is(private.refinements_used(pg_temp.id_of('b'), array[pg_temp.set_of('one')]), 0,
  'nor is one that failed');
select is(pg_temp.refine('b', array[pg_temp.set_of('one')]), 'started', 'the first that counts');
select is(pg_temp.refine('b', array[pg_temp.set_of('two')]), 'started', 'one of another set');
select is(pg_temp.refine('b', array[pg_temp.set_of('one'), pg_temp.set_of('two')]), 'started',
  'one of both');
select results_eq(
  $$select private.refinements_used(pg_temp.id_of('b'), array[pg_temp.set_of('one')]),
    private.refinements_used(pg_temp.id_of('b'), array[pg_temp.set_of('two')]),
    private.refinements_used(pg_temp.id_of('b'),
      array[pg_temp.set_of('one'), pg_temp.set_of('two')])$$,
  $$values (2, 2, 3)$$, 'one of both counts for each, and once for the two together');
select results_eq(
  $$select verdict, set_limit, used, message_id
    from pg_temp.start('b', array[pg_temp.set_of('one'), pg_temp.set_of('two')])$$,
  $$values ('refine_limit', 3, 3, null::bigint)$$, 'at the limit it is refused');
select is(pg_temp.refine('b', array[pg_temp.set_of('one')]), 'started',
  'while a set under it goes on');
select is(pg_temp.refine('b', array[pg_temp.set_of('one')]), 'refine_limit', 'to its own limit');
select pg_temp.sign_in('b');
select results_eq(
  $$select * from public.refinement_allowance(array[pg_temp.set_of('one')])$$,
  $$values (true, false, 3, 3)$$, 'the allowance counts the same');
select results_eq(
  $$select used from public.refinement_allowance(array[pg_temp.set_of('other')])$$,
  $$values (null::integer)$$, 'and says nothing of another user''s set');
reset role;

-- The day's tokens and the model.

update private.assistant_token_budgets set daily_tokens = 1 where plan = 'free';
select is((select verdict from pg_temp.start('b', array[pg_temp.set_of('two')])), 'rate_limited',
  'a day''s tokens spent refuse it');
update private.assistant_token_budgets set daily_tokens = null where plan = 'free';
with c as (
  insert into private.assistant_configurations (plan, provider, model, prompt_version_id,
    web_search, max_searches, reasoning_effort, reading_provider, reading_model, reading_effort)
  values ('free', 'openrouter', 'vendor/talks', 1, false, 3, 'low', 'openrouter', 'vendor/reads',
    'none') returning id
)
update private.assistant_configuration_labels as l set configuration_id = c.id
  from c where l.plan = 'free' and l.label = 'active';
select results_eq(
  $$select model, reasoning_effort from pg_temp.start('b', array[pg_temp.set_of('two')])$$,
  $$values ('vendor/talks', 'low')$$, 'the conversation''s model refines cards');
select pg_temp.finish('b', false);
select results_eq(
  $$select model, reasoning_effort from pg_temp.start('b', array[pg_temp.set_of('two')], true)$$,
  $$values ('vendor/reads', 'none')$$, 'and the reading model those beside a photo');
select results_eq(
  $$select reads_photo from private.refinements order by message_id desc limit 2$$,
  $$values (true), (false)$$, 'and the record tells which of the two models its tokens are of');
select pg_temp.finish('b', false);
delete from private.provider_keys;
select is((select verdict from pg_temp.start('b', array[pg_temp.set_of('two')])), 'unavailable',
  'without a key it is unavailable');

-- No client reaches the tables or the service functions.

select is((select count(*) from information_schema.columns
    where table_schema = 'private' and table_name = 'refinements'
      and data_type not in ('bigint', 'ARRAY', 'boolean')), 0::bigint,
  'a refinement''s row has no column for text');
select pg_temp.sign_in('b');
select throws_ok($$select * from private.refinements$$, '42501', null,
  'a signed-in user reads no refinement');
select throws_ok($$select public.begin_refinement(pg_temp.id_of('b'), null, false)$$, '42501',
  null, 'and begins none itself');
select throws_ok($$select public.open_card_set(1)$$, '42501', null, 'and names no set');
reset role;

select lives_ok($$select private.revert_refinements()$$, 'the revert runs');
select is((select count(*) from pg_proc as p join pg_namespace as n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private')
      and p.proname ~ '(refinement|card_set)' and p.proname <> 'revert_refinements'),
  0::bigint, 'and leaves no function');

select * from finish();
rollback;
