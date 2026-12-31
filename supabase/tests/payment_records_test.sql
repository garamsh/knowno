-- The records kept by law (ADR 0365): one row per payment however often it arrives, filled by what
-- arrives later, left alone by the account's deletion, written through one function by the
-- service role and by nothing else, purged once its period has passed, and the deleted account's
-- email emptied in the audit log.
begin;
select plan(24);

delete from private.admin_audit;

-- U buys, T is a marked test account, N never buys.
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'buyer@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'tester@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'none@example.com');
insert into private.test_accounts (user_id) values ('00000000-0000-4000-8000-00000000000b');

-- What the webhook function sends for the user whose id ends in [who], as the service role.
create function pg_temp.pay(who text, payment jsonb) returns integer language plpgsql as $$
declare
  answer integer;
begin
  perform set_config('role', 'service_role', true);
  select public.record_store_payments(('00000000-0000-4000-8000-00000000000' || who)::uuid,
    jsonb_build_array(payment)) into answer;
  reset role;
  return answer;
end;
$$;

-- What a read says of a month's purchase, and what its event says, with an amount.
create function pg_temp.read_of(order_number text, paid_at text) returns jsonb language sql as $$
  select jsonb_build_object('order_number', order_number, 'store', 'app_store',
    'product', 'app.knowno.plus.monthly', 'plan', 'pro', 'paid_at', paid_at,
    'expires_at', paid_at::timestamptz + interval '1 month', 'sandbox', false);
$$;

select is(pg_temp.pay('a', pg_temp.read_of('1001', '2026-01-10T00:00:00.000Z')), 1,
  'a payment is written');
select results_eq(
  $$select email, order_number, amount, currency, refunded_at, sandbox from legal.payment_records$$,
  $$values ('buyer@example.com', '1001', null::numeric, null::text, null::timestamptz, false)$$,
  'with the account''s email, and no amount where none was said');

select pg_temp.pay('a', pg_temp.read_of('1001', '2026-01-10T00:00:00.000Z')
  || '{"amount": 4900, "currency": "KRW"}');
select pg_temp.pay('a', pg_temp.read_of('1001', '2026-01-10T00:00:00.000Z'));
select results_eq(
  $$select count(*), max(amount), max(currency) from legal.payment_records$$,
  $$values (1::bigint, 4900::numeric, 'KRW')$$,
  'the same payment again is one row, its event filling the amount and a later read keeping it');

select pg_temp.pay('a', (pg_temp.read_of(null, '2026-01-10T00:00:00.400Z') - 'order_number'));
select is((select count(*) from legal.payment_records), 1::bigint,
  'a payment with no order number is the one paid in the same second');

select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z'));
select is((select count(*) from legal.payment_records), 2::bigint, 'a renewal is another row');

select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z')
  || '{"refunded_at": "2026-02-12T00:00:00.000Z"}');
select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z')
  || '{"refund_amount": 4900}');
select results_eq(
  $$select order_number, refunded_at, refund_amount from legal.payment_records
    order by paid_at$$,
  $$values ('1001', null::timestamptz, null::numeric),
    ('1002', '2026-02-12T00:00:00Z'::timestamptz, 4900::numeric)$$,
  'a refund that comes later fills the refunded payment''s row alone');

select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z')
  || '{"refund_reversed": true}');
select results_eq(
  $$select refunded_at, refund_amount from legal.payment_records where order_number = '1002'$$,
  $$values (null::timestamptz, null::numeric)$$,
  'a reversed refund is taken off');

select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z')
  || '{"refund_seen_at": "2026-02-15T00:00:00.000Z", "refund_amount": 4900}');
select pg_temp.pay('a', pg_temp.read_of('1002', '2026-02-10T00:00:00.000Z')
  || '{"refunded_at": "2026-02-12T00:00:00.000Z"}');
select is((select refunded_at from legal.payment_records where order_number = '1002'),
  '2026-02-12T00:00:00Z'::timestamptz,
  'a refund is dated by its event until a read says when, and then by the read');
select pg_temp.pay('a', pg_temp.read_of('1004', '2026-02-10T00:00:00.000Z'));
select is((select count(*) from legal.payment_records where paid_at = '2026-02-10T00:00:00Z'),
  2::bigint, 'two order numbers paid in one second are two payments');

select is(pg_temp.pay('c', pg_temp.read_of('2001', '2026-01-10T00:00:00.000Z')
  || '{"sandbox": true}'), 0, 'a test purchase of an ordinary account is not kept');
select is(pg_temp.pay('b', pg_temp.read_of('2002', '2026-01-10T00:00:00.000Z')
  || '{"sandbox": true}'), 1, 'one of a marked test account is');
select results_eq(
  $$select distinct email from legal.payment_records order by 1$$,
  $$values ('buyer@example.com'), ('tester@example.com')$$,
  'a user who paid for nothing has no row');

-- A failure names no value of the row.
select throws_ok(
  $$select pg_temp.pay('a', '{"order_number": "3001", "paid_at": "not a time"}')$$,
  'P0001', 'a payment was not recorded (SQLSTATE 22007)', 'a bad payment fails without its values');

-- Who reaches it.
select ok(not has_schema_privilege(r.role, 'legal', 'usage')
    and not has_table_privilege(r.role, 'legal.payment_records', 'select, insert, update, delete'),
  r.role || ' has no access to the records')
from (values ('anon'), ('authenticated'), ('service_role')) as r (role);
select ok(has_function_privilege('service_role',
    'public.record_store_payments(uuid, jsonb)', 'execute')
  and not has_function_privilege('authenticated',
    'public.record_store_payments(uuid, jsonb)', 'execute')
  and not has_function_privilege('anon',
    'public.record_store_payments(uuid, jsonb)', 'execute'),
  'the service role alone writes, through the function');

-- The account is deleted.
insert into private.admin_audit (admin_id, admin_email, action, target_kind, target_id, detail)
values
  (null, 'revenuecat', 'store_grant_plan', 'user', '00000000-0000-4000-8000-00000000000a',
    '{"email": "buyer@example.com", "plan": "pro"}'),
  ('00000000-0000-4000-8000-00000000000a', 'buyer@example.com', 'set_test_account', 'user',
    '00000000-0000-4000-8000-00000000000b', '{"email": "tester@example.com"}');
insert into private.store_grants (user_id, plan, version_id)
  values ('00000000-0000-4000-8000-00000000000a', 'pro',
    (private.plan_version_at('pro', now())).id);
delete from auth.users where id = '00000000-0000-4000-8000-00000000000a';

select results_eq(
  $$select count(*), min(email) from legal.payment_records
    where user_id = '00000000-0000-4000-8000-00000000000a'$$,
  $$values (3::bigint, 'buyer@example.com')$$,
  'the records stay after the account is deleted');
select is_empty(
  $$select 1 from private.store_grants where user_id = '00000000-0000-4000-8000-00000000000a'$$,
  'the rest of the account goes');
select results_eq(
  $$select detail from private.admin_audit order by id$$,
  $$values ('{"email": "", "plan": "pro"}'::jsonb), ('{"email": "tester@example.com"}'::jsonb)$$,
  'the audit entries stay, the deleted account''s email emptied and another''s kept');

select pg_temp.pay('a', pg_temp.read_of('1001', '2026-01-10T00:00:00.000Z')
  || '{"refunded_at": "2026-03-01T00:00:00.000Z"}');
select is((select refunded_at from legal.payment_records where order_number = '1001'),
  '2026-03-01T00:00:00Z'::timestamptz, 'a refund after the deletion marks the kept row');
select is(pg_temp.pay('a', pg_temp.read_of('1003', '2026-03-10T00:00:00.000Z')), 0,
  'no row is begun for a deleted account');

-- The purge. Rows on each side of each period.
delete from legal.payment_records;
insert into legal.payment_records (user_id, order_number, paid_at, refunded_at, sandbox)
select '00000000-0000-4000-8000-00000000000a', r.name, now() - r.paid, now() - r.refunded,
  r.sandbox
from (values
  ('old', interval '5 years 1 day', null::interval, false),
  ('young', interval '5 years' - interval '1 day', null, false),
  ('refunded lately', interval '6 years', interval '1 year', false),
  ('old test', interval '31 days', null, true),
  ('young test', interval '29 days', null, true)
) as r (name, paid, refunded, sandbox);
select private.purge_payment_records();
select results_eq(
  $$select order_number from legal.payment_records order by 1$$,
  $$values ('refunded lately'), ('young'), ('young test')$$,
  'a row goes 5 years after its payment or refund, a test purchase after 30 days');
select results_eq(
  $$select schedule, command from cron.job where jobname = 'purge-payment-records'$$,
  $$values ('20 18 * * *', 'select private.purge_payment_records()')$$,
  'the purge runs daily');

select * from finish();
rollback;
