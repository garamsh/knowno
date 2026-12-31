-- The photos Free and Plus (`pro`) each allow, for the page that compares them (ADR 0360):
-- `my_plan()` and `extraction_allowance()` answer the caller's own plan alone.
--
-- Adds `public.plan_photo_limits()`, executable by `authenticated` alone. It reads the versions in
-- `private.plan_versions` and changes no table or row: additive for the deployed web and apps.

-- One row for `free`, then one for `pro`: the photos of the plan's version a term beginning now
-- takes (`private.plan_version_at`), and whether they are counted over a `month` or a `day`. No
-- gift, count or other term of a plan is in it, and a plan without a version has no row.
create function public.plan_photo_limits()
returns table (plan text, photo_limit integer, period text)
language sql
stable
security definer
set search_path = ''
as $$
  select sold.plan, v.amount, private.quota_period(v.quota)
  from unnest(array['free', 'pro']) with ordinality as sold (plan, position)
  cross join lateral private.plan_version_at(sold.plan, now()) as v
  where v.id is not null
  order by sold.position;
$$;

revoke all on function public.plan_photo_limits() from public, anon, service_role;
grant execute on function public.plan_photo_limits() to authenticated;
