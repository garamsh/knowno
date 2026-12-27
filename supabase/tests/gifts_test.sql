-- Gifts (ADR 0308): who may give and be given one, how Plus days stack and end, how gifted photos are
-- drawn and returned, what a purchase, a store notice and a gift taken back leave, what the
-- recipient reads, the safety cap on a plan with no limit, and the revert.
begin;
select plan(84);

delete from private.admin_audit;
insert into private.provider_keys (provider, secret_id, last_four)
  values ('openrouter', vault.create_secret('sk-or-test-key-0000'), '0000');
-- The plans' own monthly photo limits, in force since before this month: `pro` is 플러스 and `max`
-- 프로.
delete from private.plan_versions where plan <> 'special';
insert into private.plan_versions (plan, quota, amount, starts_at) values
  ('free', 'monthly', 10, date_trunc('month', now(), 'Asia/Seoul') - interval '90 days'),
  ('pro', 'monthly', 100, date_trunc('month', now(), 'Asia/Seoul') - interval '90 days'),
  ('max', 'monthly', 1000, date_trunc('month', now(), 'Asia/Seoul') - interval '90 days');
with c as (
  insert into private.ai_configurations (plan, provider, model, prompt_version_id)
  select p.plan, 'openrouter', 'vendor/' || p.plan, 1
  from (values ('free'), ('pro'), ('max'), ('special')) as p (plan)
  returning id, plan
)
insert into private.ai_configuration_labels (plan, label, configuration_id)
  select c.plan, 'active', c.id from c
  on conflict (plan, label) do update set configuration_id = excluded.configuration_id;

-- A is an admin; B to F and 4 are Free users; 1 is on 스페셜; 2 has a 프로 grant.
insert into auth.users (id, email, created_at)
  select ('00000000-0000-4000-8000-00000000000' || w)::uuid, w || '@example.com',
    now() - interval '90 days'
  from unnest(array['a', 'b', 'c', 'd', 'e', 'f', '1', '2', '4']) as w;
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.user_plans (user_id, plan, version_id)
  select '00000000-0000-4000-8000-000000000001', 'special', v.id
  from private.plan_versions as v where v.plan = 'special' order by v.id desc limit 1;
insert into private.user_plans (user_id, plan, version_id)
  select '00000000-0000-4000-8000-000000000002', 'max', v.id
  from private.plan_versions as v where v.plan = 'max';

create function pg_temp.id(who text) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-00000000000' || who)::uuid;
$$;

-- Signs in as [who], [minutes] after its sign-in.
create function pg_temp.sign_in(who text, minutes integer default 1) returns void
language sql as $$
  select set_config('request.jwt.claims', format(
    '{"sub":"00000000-0000-4000-8000-00000000000%s","role":"authenticated","amr":[{"method":"oauth","timestamp":%s}]}',
    who, floor(extract(epoch from now()) - minutes * 60)::bigint), true);
$$;

create function pg_temp.give(who text, kind text, amount integer, next_month boolean default false)
returns text language plpgsql as $$
begin
  perform pg_temp.sign_in('a');
  return public.admin_give_gift(
    pg_temp.id(who), kind, amount, 'made-up reason', gen_random_uuid(), next_month);
end;
$$;

create function pg_temp.gift(who text, kind text, nth integer default 1) returns bigint
language sql as $$
  select id from private.gifts as g where g.user_id = pg_temp.id(who) and g.kind = gift.kind
  order by g.id offset nth - 1 limit 1;
$$;

create function pg_temp.take_back(gift bigint) returns text language plpgsql as $$
begin
  perform pg_temp.sign_in('a');
  return public.admin_revoke_gift(gift);
end;
$$;

create function pg_temp.mine(who text)
returns table (plan text, source text, photo_limit integer, used integer) language plpgsql as $$
begin
  perform pg_temp.sign_in(who);
  return query select m.plan, m.source, m.photo_limit, m.used from public.my_plan() as m;
end;
$$;

create function pg_temp.photo(who text) returns bigint language sql as $$
  select usage_id from public.begin_extraction(pg_temp.id(who));
$$;

create function pg_temp.finish(usage bigint, outcome text) returns void language sql as $$
  select public.finish_extraction(usage, outcome, 1, 1000,
    case outcome when 'ok' then 3 else 0 end, 0,
    case when outcome in ('ok', 'no_cards') then array[]::text[] else array['timeout'] end);
$$;

-- Reads [n] photos for [who], each ending in [outcome], and answers how many were let through.
create function pg_temp.read(who text, n integer, outcome text default 'ok') returns integer
language plpgsql as $$
declare
  through integer := 0;
  usage bigint;
begin
  for i in 1..n loop
    usage := pg_temp.photo(who);
    if usage is not null then
      through := through + 1;
      perform pg_temp.finish(usage, outcome);
    end if;
  end loop;
  return through;
end;
$$;

create function pg_temp.midnight(days integer) returns timestamptz language sql as $$
  select (date_trunc('day', now() at time zone 'Asia/Seoul') + make_interval(days => days))
    at time zone 'Asia/Seoul';
$$;

-- Who may give, and to whom.

select pg_temp.sign_in('b');
select throws_ok($$select public.admin_give_gift(pg_temp.id('c'), 'plus', 7, 'r', gen_random_uuid())$$, '42501', null,
  'a user gives nothing');
select throws_ok($$select public.admin_revoke_gift(1)$$, '42501', null, 'nor takes back');
select throws_ok($$select * from public.admin_user_gifts(pg_temp.id('c'))$$, '42501', null,
  'nor reads another''s gifts');
select pg_temp.sign_in('a', 11);
select is(public.admin_give_gift(pg_temp.id('b'), 'plus', 7, 'r', gen_random_uuid()), 'reauth',
  'an admin who signed in over 10 minutes ago signs in again');
select pg_temp.sign_in('a');
select is(public.admin_give_gift(pg_temp.id('9'), 'plus', 7, 'r', gen_random_uuid()), 'no_user', 'no such user');
select is(public.admin_give_gift(pg_temp.id('b'), 'plus', 7, '  ', gen_random_uuid()), 'bad_gift',
  'a reason is asked');
select is(public.admin_give_gift(pg_temp.id('b'), 'plus', 7, 'r', null), 'bad_gift',
  'and a request number');
select is(pg_temp.give('b', 'plus', 32), 'bad_gift', 'at most 31 days');
select is(pg_temp.give('b', 'photos', 201), 'bad_gift', 'and 200 photos');
select is(pg_temp.give('b', 'cards', 1), 'bad_gift', 'of those two kinds');
select is(pg_temp.give('a', 'photos', 5), 'not_eligible', 'none for an admin');
select is(pg_temp.give('1', 'photos', 5), 'not_eligible', 'nor for 스페셜');
select is(pg_temp.give('2', 'plus', 5), 'not_eligible', 'nor for 프로');

-- Plus days.

select is(pg_temp.give('b', 'plus', 7), 'given', 'control: 7 days of Plus');
select is((select ends_at from private.gifts where id = pg_temp.gift('b', 'plus')),
  pg_temp.midnight(8), 'end at the midnight 7 days after today');
select results_eq($$select plan, source, photo_limit from pg_temp.mine('b')$$,
  $$values ('pro', 'admin', 100)$$, 'the user is on Plus, its source one the apps in use know');
select pg_temp.sign_in('b');
select is((select token_budget from public.assistant_allowance()), 2000000::bigint,
  'with Plus''s 말랑이 budget');
select is(pg_temp.give('b', 'plus', 3), 'given', 'a second gift of days');
select results_eq(
  $$select starts_at, ends_at from private.gifts where id = pg_temp.gift('b', 'plus', 2)$$,
  $$values (pg_temp.midnight(8), pg_temp.midnight(11))$$, 'waits behind the first');
select is(pg_temp.take_back(pg_temp.gift('b', 'plus')), 'revoked', 'the first taken back');
select results_eq(
  $$select starts_at, ends_at from private.gifts where id = pg_temp.gift('b', 'plus', 2)$$,
  $$values (now(), pg_temp.midnight(4))$$, 'the second moves up to now');
select is(pg_temp.take_back(pg_temp.gift('b', 'plus')), 'none', 'a gift is taken back once');
select is(pg_temp.take_back(pg_temp.gift('b', 'plus', 2)), 'revoked', 'the second too');
select results_eq($$select plan, source, photo_limit from pg_temp.mine('b')$$,
  $$values ('free', 'none', 10)$$, 'and Plus ends at once');

-- A photo read while a gift gives Plus is not counted against Free.

select pg_temp.give('c', 'plus', 1);
select pg_temp.finish(pg_temp.photo('c'), 'ok');
select pg_temp.finish(pg_temp.photo('c'), 'ok');
select pg_temp.finish(pg_temp.photo('c'), 'ok');
select results_eq($$select photo_limit, used from pg_temp.mine('c')$$, $$values (100, 3)$$,
  'in the gift they count against Plus');
update private.gifts set starts_at = now() - interval '2 days', ends_at = now()
  where id = pg_temp.gift('c', 'plus');
select results_eq($$select plan, photo_limit, used from pg_temp.mine('c')$$,
  $$values ('free', 10, 0)$$, 'after it, none counts against Free');

-- A purchase and a plan an admin gave.

select is(pg_temp.give('d', 'plus', 5), 'given', 'a gift before a purchase');
select is(public.apply_store_entitlement(pg_temp.id('d'), 'pro', now() + interval '30 days', true),
  'granted', 'the purchase is taken');
select is((select source from pg_temp.mine('d')), 'store', 'and goes ahead of the gift');
select is(pg_temp.give('d', 'plus', 1), 'paid', 'no days for a user paying for Plus');
select is(pg_temp.give('d', 'photos', 3), 'given', 'photos for one');
select is((select photo_limit from pg_temp.mine('d')), 103, 'add to Plus''s limit');
select is(public.apply_store_entitlement(pg_temp.id('d'), null, null, false), 'ended',
  'a store notice ending the purchase');
select results_eq($$select plan, photo_limit from pg_temp.mine('d')$$, $$values ('pro', 103)$$,
  'leaves the gifts');
insert into private.user_plans (user_id, plan, version_id)
  select pg_temp.id('e'), 'pro', v.id from private.plan_versions as v where v.plan = 'pro';
select is(pg_temp.give('e', 'plus', 1), 'has_plan', 'no days on a Plus an admin gave');
select is(pg_temp.give('e', 'photos', 1), 'given', 'photos on it');

-- Gifted photos, drawn after the plan's own.

select pg_temp.give('f', 'photos', 2);
select is((select photo_limit from pg_temp.mine('f')), 12, 'Free''s 10 and 2 given');
select is(pg_temp.read('f', 10), 10, 'Free''s own');
select is((select count(*)::integer from private.extraction_calls where photo_gift_id is not null), 0,
  'are used first');
select pg_temp.read('f', 1, 'no_cards');
select is((select count(*)::integer from private.extraction_calls
    where photo_gift_id = pg_temp.gift('f', 'photos')), 1, 'then the gift''s');
select results_eq($$select photo_limit, used from pg_temp.mine('f')$$, $$values (12, 10)$$,
  'a gifted photo with no cards comes back');
select is(pg_temp.read('f', 3), 2, 'refused once both are spent');
select results_eq($$select photo_limit, used from pg_temp.mine('f')$$, $$values (12, 12)$$,
  'all used');
select pg_temp.sign_in('a');
select results_eq($$select kind, amount, used from public.admin_user_gifts(pg_temp.id('f'))$$,
  $$values ('photos', 2, 2)$$, 'the admin reads the photos drawn, the returned one left out');
select results_eq($$select amount, used from public.admin_user_plan(pg_temp.id('f'))$$,
  $$values (12, 12)$$, 'the admin reads the limit with the gift in it');
select is(pg_temp.take_back(pg_temp.gift('f', 'photos')), 'revoked', 'the photos taken back');
select results_eq($$select photo_limit, used from pg_temp.mine('f')$$, $$values (10, 10)$$,
  'what was used is no debt');
select pg_temp.sign_in('a');
select results_eq($$select amount, used from public.admin_user_plan(pg_temp.id('f'))$$,
  $$values (10, 10)$$, 'and the admin reads the plan''s alone again');

-- A user past the plan's limit, after 40 photos on a purchase of Plus since refunded.

select public.apply_store_entitlement(pg_temp.id('4'), 'pro', now() + interval '30 days', true);
select pg_temp.read('4', 40);
select public.apply_store_entitlement(pg_temp.id('4'), null, null, false);
select results_eq($$select plan, photo_limit, used from pg_temp.mine('4')$$,
  $$values ('free', 10, 40)$$, 'past Free''s 10');
select is(pg_temp.read('4', 1), 0, 'and refused');
select is(pg_temp.give('4', 'photos', 5), 'given', '5 photos given');
select results_eq($$select photo_limit, used from pg_temp.mine('4')$$, $$values (45, 40)$$,
  'stated above what is already used');
select pg_temp.sign_in('a');
select results_eq($$select amount, used from public.admin_user_plan(pg_temp.id('4'))$$,
  $$values (45, 40)$$, 'and to the admin alike');
select is(pg_temp.read('4', 10, 'model_error'), 10, 'the gift is read past the plan''s limit');
select results_eq($$select photo_limit, used from pg_temp.mine('4')$$, $$values (45, 40)$$,
  'its failed photos come back, as far as Free''s 10 a month');
select is(pg_temp.read('4', 1, 'model_error'), 1, 'an eleventh failure');
select is(pg_temp.read('4', 9), 4, 'counts, leaving 4 of the 5');
select results_eq($$select photo_limit, used from pg_temp.mine('4')$$, $$values (45, 45)$$,
  'and no more');

-- One request gives once.

create function pg_temp.request(who text, amount integer, number text default '1') returns text
language plpgsql as $$
begin
  perform pg_temp.sign_in('a');
  return public.admin_give_gift(pg_temp.id(who), 'photos', amount, 'made-up reason',
    ('00000000-0000-4000-9000-00000000000' || number)::uuid);
end;
$$;

select is(pg_temp.request('b', 5), 'given', 'a request');
select is(pg_temp.request('b', 5), 'given', 'sent again is answered as before');
select is((select count(*)::integer from private.gifts
    where user_id = pg_temp.id('b') and kind = 'photos'), 1, 'and gives once');
select is((select count(*)::integer from private.admin_audit
    where action = 'give_gift' and target_id = pg_temp.id('b')::text
      and detail ->> 'kind' = 'photos'), 1, 'recorded once');
select is(pg_temp.request('b', 6), 'request_reused', 'its number with another amount');
select is(pg_temp.request('c', 5), 'request_reused', 'or for another user');
select is(pg_temp.request('b', 5, '2'), 'given', 'control: another number gives again');

-- What the recipient reads, and the record.

select pg_temp.sign_in('d');
select results_eq($$select kind, amount, seen from public.my_gifts()$$,
  $$values ('plus', 5, false), ('photos', 3, false)$$, 'the recipient reads its live gifts');
select public.mark_my_gifts_seen();
select results_eq($$select distinct seen from public.my_gifts()$$, $$values (true)$$, 'seen once');
select pg_temp.sign_in('c');
select is_empty($$select * from public.my_gifts()$$, 'none of another''s, nor an ended one');
select results_eq(
  $$select detail ->> 'email', detail ->> 'reason' from private.admin_audit
    where action = 'give_gift' and target_id = pg_temp.id('f')::text$$,
  $$values ('f@example.com', 'made-up reason')$$, 'the record holds the reason');

-- A photo left without an outcome counts for 5 minutes and no longer
-- (20261227073000_count_photos_that_made_cards.sql), with gifts as without.

insert into auth.users (id, email, created_at)
  values (pg_temp.id('3'), '3@example.com', now() - interval '90 days');
select isnt(pg_temp.photo('3'), null, 'one photo');
select isnt(pg_temp.photo('3'), null, 'and another');
update public.extraction_usage as u
  set created_at = now() - case
    when u.id = (select min(id) from public.extraction_usage where user_id = pg_temp.id('3'))
    then interval '4 minutes' else interval '6 minutes' end
  where u.user_id = pg_temp.id('3');
select is(
  private.photos_counted(pg_temp.id('3'), 'free',
    date_trunc('month', now() - interval '6 minutes', 'Asia/Seoul')),
  1, 'without an outcome, counted at 4 minutes and returned at 6');

-- The safety cap on a plan with no limit.

update private.safety_caps set amount = 2;
select isnt(pg_temp.photo('1'), null, '스페셜 under the cap');
select isnt(pg_temp.photo('1'), null, 'up to it');
select results_eq(
  $$select allowed, photo_limit, period from public.begin_extraction(pg_temp.id('1'))$$,
  $$values (false, 2, 'day')$$, 'refused past it, the cap stated');
select is(pg_temp.photo('1'), null, 'again');
select is((select count(*)::integer from private.admin_audit where action = 'safety_cap_reached'), 1,
  'recorded once a day');

update private.assistant_token_budgets set daily_tokens = 3000000 where plan = 'special';
select pg_temp.sign_in('1');
select results_eq($$select token_budget, tokens_left from public.assistant_allowance()$$,
  $$values (null::bigint, null::bigint)$$, '스페셜 reads no 말랑이 budget');
select results_eq(
  $$select token_budget, allowed from public.begin_assistant_message(pg_temp.id('1'))$$,
  $$values (null::bigint, true)$$, 'nor is told one with a message');
update private.assistant_token_budgets set daily_tokens = 0 where plan = 'special';
select results_eq(
  $$select outcome, token_budget
    from public.start_assistant_job(pg_temp.id('1'), gen_random_uuid(), array[]::uuid[], '')$$,
  $$values ('rate_limited', 0::bigint)$$, 'a photo job past the cap is refused');
select is((select count(*)::integer from private.admin_audit
    where action = 'safety_cap_reached' and detail ->> 'kind' = 'assistant_tokens'), 1,
  'and recorded');

-- The revert.

select lives_ok($$select private.revert_gifts()$$, 'the revert runs');
select results_eq($$select plan from pg_temp.mine('d')$$, $$values ('free')$$, 'no gift is live');
select isnt(pg_temp.photo('1'), null, 'the cap is lifted');

select * from finish();
rollback;
