-- Adds `pdf_max_mb` to `public.plan_photo_limits()`: the largest PDF, in 1,048,576 bytes, Free and
-- Plus (`pro`) each open, for the app to say before Plus is bought whether it opens the one picked
-- (ADR 0367). The columns it returned keep their names, types and order, so a client reading only
-- them is unaffected. No table or row changes.
--
-- A function's returned columns cannot be replaced, so it is dropped and created again.
--
-- Revert, run once against production: drop the function, then create it and grant it as
-- `20261227110000_plan_photo_limits.sql` does. That comes before
-- `private.revert_photo_terms()`, which drops the table this reads: every call would fail after it.
drop function public.plan_photo_limits();

-- One row for `free`, then one for `pro`: the photos of the plan's version a term beginning now
-- takes (`private.plan_version_at`), whether they are counted over a `month` or a `day`, and the
-- plan's PDF size (`private.photo_terms`), null where the plan opens none. A plan without a version
-- has no row.
create function public.plan_photo_limits()
returns table (plan text, photo_limit integer, period text, pdf_max_mb integer)
language sql
stable
security definer
set search_path = ''
as $$
  select sold.plan, v.amount, private.quota_period(v.quota),
    case when t.pdf_open then t.pdf_max_mb end
  from unnest(array['free', 'pro']) with ordinality as sold (plan, position)
  cross join lateral private.plan_version_at(sold.plan, now()) as v
  left join private.photo_terms as t on t.plan = sold.plan
  where v.id is not null
  order by sold.position;
$$;

revoke all on function public.plan_photo_limits() from public, anon, service_role;
grant execute on function public.plan_photo_limits() to authenticated;
