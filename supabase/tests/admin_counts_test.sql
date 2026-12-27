-- The admin area's counts, failures and test accounts (ADR 0296): each new or replaced function
-- refuses a signed-in user who is not an admin and anon, a test account leaves the people counts
-- and the list, and the failures carry a time, a plan and a kind alone.
begin;
select plan(28);

delete from private.admin_audit;

-- A is an admin, B studies and has reached its plan's photos, C is to be a test account.
create function pg_temp.id(who text) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;
grant execute on function pg_temp.id(text) to public;

insert into auth.users (id, email, created_at) values
  (pg_temp.id('a'), 'admin@example.com', now() - interval '40 days'),
  (pg_temp.id('b'), 'bora@example.com', now() - interval '10 days'),
  (pg_temp.id('c'), 'tester@example.com', now());
insert into private.admins (user_id) values (pg_temp.id('a'));
insert into auth.identities (provider_id, user_id, identity_data, provider, created_at, updated_at)
values
  ('b-apple', pg_temp.id('b'), '{"sub":"b-apple"}', 'apple', now() - interval '1 day', now()),
  ('b-google', pg_temp.id('b'), '{"sub":"b-google"}', 'google', now() - interval '9 days', now());
insert into public.decks (id, user_id, name, created_at, updated_at) values
  ('d0000000-0000-4000-8000-0000000000b1', pg_temp.id('b'), 'French', now(), now()),
  ('d0000000-0000-4000-8000-0000000000c1', pg_temp.id('c'), 'Trial', now(), now());
insert into public.cards (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at) values
  ('c0000000-0000-4000-8000-0000000000b1', pg_temp.id('b'), 'd0000000-0000-4000-8000-0000000000b1',
    '[]', '[]', 'b', 'manual', now(), now()),
  ('c0000000-0000-4000-8000-0000000000c1', pg_temp.id('c'), 'd0000000-0000-4000-8000-0000000000c1',
    '[]', '[]', 'c', 'manual', now(), now());
insert into public.reviews (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at) values
  ('e0000000-0000-4000-8000-0000000000b1', pg_temp.id('b'), 'c0000000-0000-4000-8000-0000000000b1',
    'good', now() - interval '8 days', 1000, now()),
  ('e0000000-0000-4000-8000-0000000000c1', pg_temp.id('c'), 'c0000000-0000-4000-8000-0000000000c1',
    'good', now(), 1000, now());

-- B's photos up to its plan's amount, and one given back, which counts nowhere.
insert into public.extraction_usage (user_id, created_at)
  select pg_temp.id('b'), now()
  from private.entitlement_of(pg_temp.id('b')) as e, generate_series(1, e.amount);
insert into public.extraction_usage (user_id, created_at, given_back_at)
  values (pg_temp.id('b'), now(), now());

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

-- The role.

create function pg_temp.calls() returns setof text language sql as $$
  values
    ($q$select * from public.admin_daily_activity('UTC')$q$),
    ($q$select * from public.admin_failures()$q$),
    ($q$select public.admin_set_test_account('00000000-0000-4000-8000-00000000000f', true)$q$),
    ($q$select * from public.admin_users(sort => 'studied')$q$),
    ($q$select * from public.admin_user('00000000-0000-4000-8000-00000000000b')$q$),
    ($q$select * from public.admin_audit_log(target_user => '00000000-0000-4000-8000-00000000000b')$q$)
$$;
grant execute on function pg_temp.calls() to public;

select pg_temp.sign_in('b');
select throws_ok(c, '42501', null, 'not an admin: ' || c) from pg_temp.calls() as c;
reset role;
select pg_temp.sign_in(null);
select throws_ok(c, '42501', null, 'anon: ' || c) from pg_temp.calls() as c;
reset role;

select pg_temp.sign_in('a');

-- Before any mark: the control for what a mark leaves out.

select results_eq(
  $$select sum(new_users)::integer, sum(studied_users)::integer, count(*)::integer
    from public.admin_daily_activity('UTC', 7)$$,
  $$values (2, 2, 14)$$,
  '14 days: B joined and studied in the week before, C in this one; A joined earlier');
select results_eq(
  $$select email, limit_reached, test, month_photos > 0 from public.admin_users(sort => 'studied')$$,
  $$values ('tester@example.com', false, false, false), ('bora@example.com', true, false, true),
    ('admin@example.com', false, false, false)$$,
  'sorted by the latest answer, never last, with the limit and the month''s photos');
select results_eq(
  $$select email, total from public.admin_users(at_limit => true)$$,
  $$values ('bora@example.com', 1::bigint)$$, 'the limit filter');

-- A mark.

select is(public.admin_set_test_account(pg_temp.id('c'), true), true, 'marks an account');
select is(public.admin_set_test_account(pg_temp.id('c'), true), false, 'a second mark changes nothing');
select is(public.admin_set_test_account(pg_temp.id('f'), true), false, 'no such user');
select results_eq(
  $$select sum(new_users)::integer, sum(studied_users)::integer
    from public.admin_daily_activity('UTC', 7)$$,
  $$values (1, 1)$$, 'a test account leaves the daily counts');
select results_eq(
  $$select new_users_this::integer, studied_this::integer from public.admin_week_activity('UTC')$$,
  $$values (0, 0)$$, 'and the week''s');
select results_eq(
  $$select users::integer, studied_today::integer from public.admin_overview(now() - interval '1 hour', now() - interval '7 days')$$,
  $$values (2, 0)$$, 'and the overview''s people');
select results_eq(
  $$select email from public.admin_users()$$,
  $$values ('bora@example.com'), ('admin@example.com')$$, 'and the list');
select results_eq(
  $$select email, test from public.admin_users(test_accounts => true) limit 1$$,
  $$values ('tester@example.com', true)$$, 'listed when asked for');
select results_eq(
  $$select providers, test from public.admin_user(pg_temp.id('b'))$$,
  $$values (array['google', 'apple'], false)$$, 'every linked provider, earliest first');
select results_eq(
  $$select action from public.admin_audit_log(target_user => pg_temp.id('c'))$$,
  $$values ('mark_test_account')$$, 'one user''s log');
select is_empty(
  $$select * from public.admin_audit_log(target_user => pg_temp.id('b'))$$,
  'another user''s log holds none of it');

-- The failures: one failed photo call, one failed and one answered message, one unfinished.

reset role;
insert into private.extraction_calls
  (usage_id, plan, provider, model, prompt_version_id, outcome, attempts, latency_ms,
    cards_returned, cards_dropped, failures)
select max(u.id), 'free', 'openrouter', 'vendor/model',
  (select min(v.id) from private.prompt_versions as v), 'model_error', 1, 10, 0, 0, '{model_error}'
from public.extraction_usage as u;
insert into private.assistant_messages
  (user_id, plan, configuration_id, created_at, outcome, model_calls, input_tokens,
    output_tokens, reasoning_tokens, web_search_requests, latency_ms)
select pg_temp.id('b'), 'pro', (select min(c.id) from private.assistant_configurations as c),
  now() - m.ago, m.outcome, m.n, m.n, m.n, m.n, m.n, m.n
from (values (interval '1 hour', 'time_limit', 1), (interval '2 hours', 'ok', 1),
  (interval '3 hours', null, null), (interval '91 days', 'model_error', 1)) as m (ago, outcome, n);
select pg_temp.sign_in('a');
select results_eq(
  $$select plan, kind from public.admin_failures()$$,
  $$values ('free', 'photo_model_error'), ('pro', 'assistant_time_limit'),
    ('pro', 'assistant_unrecorded')$$,
  'newest first: no answered call and none over 90 days old');
select results_eq(
  $$select kind from public.admin_failures(before => now() - interval '30 minutes', page_size => 1)$$,
  $$values ('assistant_time_limit')$$, 'a page before a time');

select * from finish();
rollback;
