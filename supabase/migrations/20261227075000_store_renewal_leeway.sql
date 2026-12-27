-- A store subscription set to renew keeps its plan for 6 hours past its end (ADR 0320): the store
-- charges at the end and reports the renewal minutes to hours later, and without the leeway a paying
-- user is on 무료 until the report. `private.store_grant_until` holds the leeway; `private.live_grant`
-- and `public.apply_store_entitlement` read it, and are otherwise as 20261110190000_store_plans.sql
-- defines them. A grant that does not renew, a cancelled one or one in its grace period, ends at its
-- end as before.
--
-- Changes no row: additive.
--
-- Revert, run once against production: `select private.revert_store_renewal_leeway();`, then
-- `drop function private.revert_store_renewal_leeway();`. It takes the leeway out of
-- `private.store_grant_until`, so every store grant ends at its end again.

-- When a store grant with the end [ends_at] stops giving its plan: 6 hours later while it [renews].
create function private.store_grant_until(ends_at timestamptz, renews boolean) returns timestamptz
language sql
stable
set search_path = ''
as $$
  select case when store_grant_until.renews then store_grant_until.ends_at + interval '6 hours'
    else store_grant_until.ends_at end;
$$;

revoke all on function private.store_grant_until(timestamptz, boolean)
  from public, anon, authenticated;

-- The grant [user_id] holds now, as 20261110190000_store_plans.sql picks it, a store grant lasting
-- until private.store_grant_until.
create or replace function private.live_grant(user_id uuid)
returns table (
  source text, plan text, granted_at timestamptz, version_id bigint, ends_at timestamptz,
  renews boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select g.source, g.plan, g.granted_at, g.version_id, g.ends_at, g.renews
  from (
    select 'admin' as source, 1 as tie, p.plan, p.granted_at, p.version_id, p.ends_at,
      false as renews
    from private.user_plans as p
    where p.user_id = live_grant.user_id and (p.ends_at is null or p.ends_at > now())
    union all
    select 'store', 0, s.plan, s.granted_at, s.version_id, s.ends_at, s.renews
    from private.store_grants as s
    where s.user_id = live_grant.user_id
      and (s.ends_at is null or private.store_grant_until(s.ends_at, s.renews) > now())
  ) as g
  order by case g.plan when 'special' then 3 when 'max' then 2 else 1 end desc, g.tie desc
  limit 1;
$$;

-- Sets [user_id]'s store grant to what RevenueCat says, as 20261110190000_store_plans.sql does; an
-- end is past once private.store_grant_until is.
create or replace function public.apply_store_entitlement(
  user_id uuid, plan text, ends_at timestamptz, renews boolean
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  want_plan text := case
    when private.store_grant_until(
      apply_store_entitlement.ends_at, apply_store_entitlement.renews) <= now() then null
    else apply_store_entitlement.plan end;
  want_renews boolean := case when want_plan is null then false
    else coalesce(apply_store_entitlement.renews, false) end;
  existing private.store_grants;
  version bigint;
  email text;
  had boolean;
begin
  select u.email into email from auth.users as u where u.id = apply_store_entitlement.user_id;
  if not found then
    return 'no_user';
  end if;
  if apply_store_entitlement.plan is not null
    and apply_store_entitlement.plan not in ('pro', 'max')
  then
    return 'bad_plan';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(apply_store_entitlement.user_id::text, 10));
  select s.* into existing from private.store_grants as s
    where s.user_id = apply_store_entitlement.user_id for update;
  had := found;
  if want_plan is null then
    if not had then
      return 'unchanged';
    end if;
    delete from private.store_grants as s where s.user_id = apply_store_entitlement.user_id;
    insert into private.admin_audit (admin_id, admin_email, action, target_kind, target_id, detail)
      values (null, 'revenuecat', 'store_end_plan', 'user', apply_store_entitlement.user_id::text,
        jsonb_build_object('email', email, 'plan', existing.plan, 'ends_at', existing.ends_at,
          'renews', existing.renews));
    return 'ended';
  end if;
  if had and existing.plan = want_plan
    and existing.ends_at is not distinct from apply_store_entitlement.ends_at
    and existing.renews = want_renews
  then
    return 'unchanged';
  end if;
  if not had or existing.plan <> want_plan then
    version := (private.plan_version_at(want_plan, now())).id;
    if version is null then
      return 'bad_plan';
    end if;
  end if;
  if not had then
    insert into private.store_grants (user_id, plan, ends_at, renews, version_id)
      values (apply_store_entitlement.user_id, want_plan, apply_store_entitlement.ends_at,
        want_renews, version);
  elsif existing.plan <> want_plan then
    update private.store_grants as s
      set plan = want_plan, ends_at = apply_store_entitlement.ends_at, renews = want_renews,
        granted_at = now(), version_id = version
      where s.user_id = apply_store_entitlement.user_id;
  else
    update private.store_grants as s
      set ends_at = apply_store_entitlement.ends_at, renews = want_renews
      where s.user_id = apply_store_entitlement.user_id;
  end if;
  insert into private.admin_audit (admin_id, admin_email, action, target_kind, target_id, detail)
    values (null, 'revenuecat', case when had then 'store_change_plan' else 'store_grant_plan' end,
      'user', apply_store_entitlement.user_id::text,
      jsonb_build_object('email', email, 'plan', want_plan,
        'ends_at', apply_store_entitlement.ends_at, 'renews', want_renews));
  return case when had then 'changed' else 'granted' end;
end;
$$;

-- The revert in the header.
create function private.revert_store_renewal_leeway() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  create or replace function private.store_grant_until(ends_at timestamptz, renews boolean)
  returns timestamptz
  language sql
  stable
  set search_path = ''
  as $fn$ select store_grant_until.ends_at $fn$;
end;
$revert$;

revoke all on function private.revert_store_renewal_leeway() from public, anon, authenticated;
