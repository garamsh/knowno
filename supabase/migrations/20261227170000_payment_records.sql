-- The transaction records the law keeps after an account is deleted (#1240, ADR 0365), and the email
-- of a deleted account emptied in the audit log. `legal.payment_records` holds one row per
-- payment, apart from every other table: no foreign key to auth.users, so deleting the account
-- leaves it, and no role the API serves can read or write it. `public.record_store_payments`, which
-- only the `store-webhook` function's service role executes, is the one way in, and
-- `private.purge_payment_records`, run daily by cron, deletes a row whose period has passed.
--
-- Changes no existing row: additive.
--
-- Revert, run once against production, which also destroys the records kept by law: first put the
-- functions back to the ones before, which call none of this, then unschedule the
-- cron job `purge-payment-records`, drop the trigger `forget_audit_email` on auth.users, the
-- functions `private.forget_audit_email()`, `private.purge_payment_records()` and
-- `public.record_store_payments(uuid, jsonb)`, and the schema `legal` with its table.

create schema legal;
revoke all on schema legal from public, anon, authenticated, service_role;

-- A column is null where the store's answer named no value: an unknown amount is null, never 0.
create table legal.payment_records (
  id bigint generated always as identity primary key,
  user_id uuid not null,
  email text,
  store text,
  order_number text,
  product text,
  plan text,
  paid_at timestamptz not null,
  expires_at timestamptz,
  amount numeric,
  currency text,
  refunded_at timestamptz,
  refund_amount numeric,
  -- A test purchase, kept only for an account marked as a test account and purged after 30 days.
  sandbox boolean not null default false
);
create unique index payment_records_order_number on legal.payment_records (order_number);
create index payment_records_user_id_paid_at on legal.payment_records (user_id, paid_at);
alter table legal.payment_records enable row level security;
revoke all on table legal.payment_records from public, anon, authenticated, service_role;

-- Writes what RevenueCat said of [user_id]'s payments, [payments] a JSON array of objects with the
-- table's columns, `refund_reversed` and `refund_seen_at`, when a refund's event happened. A payment
-- is the one with the same order number, or, where either has none, the user's paid in the same
-- second: however often it arrives it is one row, a later call fills what the row lacks, and a
-- refund marks it, its `refunded_at` standing over `refund_seen_at`. A row is begun only for a user that exists; one already
-- kept is filled after its account is deleted too. A test purchase is kept only for a test account.
-- Answers how many payments were written. A failure says no value of the row, which the database's
-- log would otherwise hold.
create function public.record_store_payments(user_id uuid, payments jsonb) returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  p record;
  kept bigint;
  owner_email text;
  written integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended(record_store_payments.user_id::text, 11));
  for p in
    select r.order_number, r.store, r.product, r.plan, date_trunc('second', r.paid_at) as paid_at,
      r.expires_at, r.amount, r.currency, r.refunded_at, r.refund_seen_at, r.refund_amount,
      coalesce(r.refund_reversed, false) as refund_reversed, coalesce(r.sandbox, false) as sandbox
    from jsonb_to_recordset(record_store_payments.payments) as r (
      order_number text, store text, product text, plan text, paid_at timestamptz,
      expires_at timestamptz, amount numeric, currency text, refunded_at timestamptz,
      refund_seen_at timestamptz, refund_amount numeric, refund_reversed boolean, sandbox boolean
    )
  loop
    if p.sandbox and not exists (select from private.test_accounts as t
      where t.user_id = record_store_payments.user_id)
    then
      continue;
    end if;
    select k.id into kept from legal.payment_records as k
      where k.order_number = p.order_number
        or (k.user_id = record_store_payments.user_id and k.paid_at = p.paid_at
          and (k.order_number is null or p.order_number is null))
      order by (k.order_number = p.order_number) desc nulls last
      limit 1
      for update;
    if found then
      update legal.payment_records as k set
        order_number = coalesce(k.order_number, p.order_number),
        store = coalesce(k.store, p.store),
        product = coalesce(k.product, p.product),
        plan = coalesce(k.plan, p.plan),
        expires_at = coalesce(p.expires_at, k.expires_at),
        amount = coalesce(k.amount, p.amount),
        currency = coalesce(k.currency, p.currency),
        refunded_at = case when p.refund_reversed then null
          else coalesce(p.refunded_at, k.refunded_at, p.refund_seen_at) end,
        refund_amount = case when p.refund_reversed then null
          else coalesce(p.refund_amount, k.refund_amount) end
        where k.id = kept;
    else
      select u.email into owner_email from auth.users as u
        where u.id = record_store_payments.user_id;
      if not found then
        continue;
      end if;
      insert into legal.payment_records (user_id, email, store, order_number, product, plan,
        paid_at, expires_at, amount, currency, refunded_at, refund_amount, sandbox)
      values (record_store_payments.user_id, owner_email, p.store, p.order_number, p.product,
        p.plan, p.paid_at, p.expires_at, p.amount, p.currency,
        coalesce(p.refunded_at, p.refund_seen_at), p.refund_amount,
        p.sandbox);
    end if;
    written := written + 1;
  end loop;
  return written;
exception when others then
  raise exception 'a payment was not recorded (SQLSTATE %)', sqlstate;
end;
$$;

revoke all on function public.record_store_payments(uuid, jsonb)
  from public, anon, authenticated, service_role;
grant execute on function public.record_store_payments(uuid, jsonb) to service_role;

-- Deletes the rows whose period has passed: 5 years from the payment, or from its refund where it
-- has one (전자상거래 등에서의 소비자보호에 관한 법률 시행령 제6조), and 30 days for a test purchase.
create function private.purge_payment_records() returns void
language sql
security definer
set search_path = ''
as $$
  delete from legal.payment_records as k
  where greatest(k.paid_at, k.refunded_at)
    < now() - case when k.sandbox then interval '30 days' else interval '5 years' end;
$$;

revoke all on function private.purge_payment_records()
  from public, anon, authenticated, service_role;

select cron.schedule('purge-payment-records', '20 18 * * *',
  'select private.purge_payment_records()');

-- Empties a deleted account's email in the audit entries about it, keeping each entry and its `email`
-- key. `admin_email`, who wrote an entry, stays.
create function private.forget_audit_email() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update private.admin_audit as a set detail = jsonb_set(a.detail, '{email}', '""')
    where a.target_kind = 'user' and a.target_id = old.id::text and a.detail ? 'email';
  return old;
end;
$$;

revoke all on function private.forget_audit_email()
  from public, anon, authenticated, service_role;

create trigger forget_audit_email before delete on auth.users
  for each row execute function private.forget_audit_email();
