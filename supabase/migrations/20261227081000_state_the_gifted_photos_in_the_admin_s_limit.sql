-- admin_user_plan states the limit the user's counted photos are held against, live photo gifts in
-- it, as my_plan() does (ADR 0308); it stated the plan's amount alone, so a user who had drawn from a
-- gift read as past its limit. The columns and grants are unchanged.
--
-- **Revert:** run this file's function with `e.amount` in place of the case.

create or replace function public.admin_user_plan(user_id uuid)
returns table (
  plan text,
  version_id bigint,
  quota text,
  amount integer,
  provider text,
  model text,
  used integer,
  granted_plan text,
  ends_at timestamptz,
  granted_at timestamptz,
  granted_by_email text,
  source text,
  store_ends_at timestamptz,
  store_renews boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select e.plan, e.version_id, e.quota,
    case when e.plan is null or private.unlimited(u.id) then e.amount
      else private.photo_limit(u.id, e.plan, e.amount, e.period_start) end,
    c.provider, c.model,
    case when e.plan is not null then private.photos_counted(u.id, e.plan, e.period_start) end,
    g.plan, g.ends_at, g.granted_at, b.email::text,
    s.source, s.ends_at, s.renews
  from auth.users as u
  left join lateral private.entitlement_of(u.id) as e on true
  left join private.ai_configuration_labels as l on l.plan = e.plan and l.label = 'active'
  left join private.ai_configurations as c on c.id = l.configuration_id
  left join private.user_plans as g on g.user_id = u.id
  left join auth.users as b on b.id = g.granted_by
  cross join lateral private.grant_source(u.id) as s
  where u.id = admin_user_plan.user_id;
end;
$$;
