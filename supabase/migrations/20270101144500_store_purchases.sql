-- What RevenueCat's events said of each purchase, by the store's order number (ADR 0359): until when
-- it was paid, and whether it was refunded. `store-webhook` writes it from an event and reads it
-- beside RevenueCat's answer, which does not say which purchase a refund was of.
--
-- Changes no existing row: additive.
--
-- Revert, run once against production: first put the `store-webhook` function back to the one
-- before, which calls none of this, then drop the functions
-- `public.record_store_purchase(uuid[], text, timestamptz, boolean, timestamptz)` and
-- `public.store_purchases(uuid, text[])` and the table `private.store_purchases`.

create table private.store_purchases (
  order_number text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  expires_at timestamptz,
  refunded boolean not null default false,
  -- When the latest event on a refund, or on one reversed, happened; null where none came.
  refund_said_at timestamptz
);
create index store_purchases_user_id on private.store_purchases (user_id);
alter table private.store_purchases enable row level security;
revoke all on table private.store_purchases from public, anon, authenticated, service_role;

-- Keeps what one event said at [said_at] of the purchase [order_number]: [expires_at], where it said
-- one, and [refunded], null where it told of no refund. Events arrive late, twice or out of order, so
-- the later end and the refund said last stand. A purchase is the first of [user_ids] that exists.
create function public.record_store_purchase(
  user_ids uuid[], order_number text, expires_at timestamptz, refunded boolean, said_at timestamptz
) returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.store_purchases as s
    (order_number, user_id, expires_at, refunded, refund_said_at)
  select record_store_purchase.order_number, u.id, record_store_purchase.expires_at,
    coalesce(record_store_purchase.refunded, false),
    case when record_store_purchase.refunded is not null then record_store_purchase.said_at end
  from auth.users as u
  where u.id = any (record_store_purchase.user_ids)
  order by array_position(record_store_purchase.user_ids, u.id)
  limit 1
  on conflict on constraint store_purchases_pkey do update set
    expires_at = greatest(s.expires_at, excluded.expires_at),
    refunded = case
      when excluded.refund_said_at > coalesce(s.refund_said_at, '-infinity') then excluded.refunded
      else s.refunded end,
    refund_said_at = greatest(s.refund_said_at, excluded.refund_said_at);
$$;
revoke all on function public.record_store_purchase(uuid[], text, timestamptz, boolean, timestamptz)
  from public, anon, authenticated, service_role;
grant execute on function
  public.record_store_purchase(uuid[], text, timestamptz, boolean, timestamptz) to service_role;

-- The purchases of [order_numbers], whoever's, since a purchase can move to another account, and
-- those of [user_id] not over, a renewal being reported after the end as for a store grant that renews;
-- `refunded_at` is when the refund's event happened.
create function public.store_purchases(user_id uuid, order_numbers text[])
returns table (order_number text, expires_at timestamptz, refunded_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select s.order_number, s.expires_at, case when s.refunded then s.refund_said_at end
  from private.store_purchases as s
  where s.order_number = any (store_purchases.order_numbers)
    or (s.user_id = store_purchases.user_id
      and private.store_grant_until(s.expires_at, true) > now());
$$;
revoke all on function public.store_purchases(uuid, text[])
  from public, anon, authenticated, service_role;
grant execute on function public.store_purchases(uuid, text[]) to service_role;
