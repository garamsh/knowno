-- What events said of each purchase (ADR 0359): the later end and the refund said last stand,
-- whatever order they arrive in; a purchase is found by its number for any account and by its user
-- until 6 hours past its end; no client role reaches it, and it goes with the account. A store plan ended at a refund
-- leaves an admin's grant, a 스페셜 one and a gift as they were.
begin;
select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'buyer@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'other@example.com');

-- What the function sends of an event [said] days from now, as the service role.
create function pg_temp.say(number text, paid_days numeric, refunded boolean, said integer,
  who text[] default '{a}') returns void language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  perform public.record_store_purchase(
    (select array_agg(('00000000-0000-4000-8000-00000000000' || w)::uuid order by n)
      from unnest(who) with ordinality as t (w, n)),
    number, now() + paid_days * interval '1 day', refunded, now() + said * interval '1 day');
  reset role;
end;
$$;

-- What the function reads for the user [who] and [numbers], in days from now.
create function pg_temp.told(who text, numbers text[] default '{}')
returns table (number text, paid_days integer, refunded_days integer) language plpgsql as $$
begin
  perform set_config('role', 'service_role', true);
  return query select p.order_number,
      (extract(epoch from p.expires_at - now()) / 86400)::integer,
      (extract(epoch from p.refunded_at - now()) / 86400)::integer
    from public.store_purchases(('00000000-0000-4000-8000-00000000000' || who)::uuid, numbers) as p
    order by 1;
  reset role;
end;
$$;

select pg_temp.say('1001', 30, null, -9);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, null::integer)$$,
  'a purchase is kept with its end and no refund');

select pg_temp.say('1001', null, true, -5);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, -5)$$,
  'a refund marks it at the event''s time, its end kept');
select pg_temp.say('1001', 30, null, -9);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, -5)$$,
  'the purchase''s own event, arriving after it, does not take the refund off');

select pg_temp.say('1001', null, false, -3);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, null::integer)$$,
  'a refund reversed takes it off');
select pg_temp.say('1001', null, true, -5);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, null::integer)$$,
  'and the refund before it, arriving again, does not put it back');
select pg_temp.say('1001', null, true, -1);
select results_eq($$select * from pg_temp.told('a')$$, $$values ('1001', 30, -1)$$,
  'control: a refund after it does');

select pg_temp.say('1002', null, true, -2);
select pg_temp.say('1002', 20, null, -4);
select pg_temp.say('1003', 10, null, -4);
select pg_temp.say('1003', 11, null, -3);
select pg_temp.say('1003', 10, null, -4);
select results_eq($$select * from pg_temp.told('a') where number <> '1001'$$,
  $$values ('1002', 20, -2), ('1003', 11, null::integer)$$,
  'a refund may come before its purchase, and of two ends the later stands');

select pg_temp.say('1004', -1, null, -31);
select is_empty($$select * from pg_temp.told('a') where number = '1004'$$,
  'a purchase past its end is not among the user''s');
select pg_temp.say('1007', -0.2, null, -30);
select pg_temp.say('1008', -0.3, null, -30);
select results_eq($$select number from pg_temp.told('a') where number in ('1007', '1008')$$,
  $$values ('1007')$$, 'but one is until 6 hours past it, while its renewal is not yet reported');
select results_eq($$select * from pg_temp.told('b', '{1001,1004}')$$,
  $$values ('1001', 30, -1), ('1004', -1, null::integer)$$,
  'and by its number it is found for any account, which has none of its own');

select pg_temp.say('1005', 30, null, 0, '{f,b}');
select pg_temp.say('1006', 30, null, 0, '{f}');
select results_eq($$select order_number, right(user_id::text, 1) from private.store_purchases
    where order_number in ('1005', '1006')$$,
  $$values ('1005', 'b')$$, 'a purchase is the first user''s that exists, and no one''s is not kept');

select ok(not has_table_privilege(r.role, 'private.store_purchases', 'select, insert, update, delete')
    and has_function_privilege(r.role, 'public.store_purchases(uuid, text[])', 'execute')
      = (r.role = 'service_role')
    and has_function_privilege(r.role,
      'public.record_store_purchase(uuid[], text, timestamptz, boolean, timestamptz)', 'execute')
      = (r.role = 'service_role'),
  r.role || ' reaches the table through the two functions at most')
from (values ('authenticated'), ('service_role')) as r (role);

-- C holds an admin's Pro, D a 스페셜 grant and B a gift of photos, each beside a store plan.
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000c', 'given@example.com'),
  ('00000000-0000-4000-8000-00000000000d', 'special@example.com');
insert into private.user_plans (user_id, plan, version_id)
  select ('00000000-0000-4000-8000-00000000000' || g.who)::uuid, g.plan, max(v.id)
  from (values ('c', 'pro'), ('d', 'special')) as g (who, plan)
  join private.plan_versions as v on v.plan = g.plan
  group by g.who, g.plan;
insert into private.gifts
  (user_id, kind, amount, reason, request_id, starts_at, ends_at, given_by)
  values ('00000000-0000-4000-8000-00000000000b', 'photos', 20, 'test', gen_random_uuid(), now(),
    now() + interval '10 days', '00000000-0000-4000-8000-00000000000c');
create function pg_temp.given() returns text language sql as $$
  select jsonb_build_object(
    'grants', (select jsonb_agg(to_jsonb(p) order by p.user_id) from private.user_plans as p),
    'gifts', (select jsonb_agg(to_jsonb(g) order by g.id) from private.gifts as g))::text;
$$;
create temp table given_before as select pg_temp.given() as held;
create function pg_temp.apply_all(ends_at timestamptz) returns text[] language plpgsql as $$
declare
  answers text[];
begin
  perform set_config('role', 'service_role', true);
  select array_agg(public.apply_store_entitlement(
      ('00000000-0000-4000-8000-00000000000' || w.who)::uuid, 'pro', ends_at, false) order by w.who)
    into answers from (values ('b'), ('c'), ('d')) as w (who);
  reset role;
  return answers;
end;
$$;
select is(pg_temp.apply_all(now() + interval '30 days') || pg_temp.apply_all(now() - interval '1 hour'),
  '{granted,granted,granted,ended,ended,ended}', 'each store plan begins and ends at its refund');
select is((select count(*) from private.user_plans) || ' ' || pg_temp.given(),
  (select '2 ' || held from given_before), 'and both grants and the gift are as they were');

delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';
select results_eq($$select order_number from private.store_purchases$$, $$values ('1005')$$,
  'an account''s purchases go with it, and another''s stay');

select * from finish();
rollback;
