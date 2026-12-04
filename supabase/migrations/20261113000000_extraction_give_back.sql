-- A photo whose answer is ready too late to reach the caller is given back (ADR 0268): its usage row
-- is marked and no longer counts against the plan's limit. The row and its call record stay, so the
-- spend stays counted. Each function below counting a limit's usage is its latest definition with
-- the marked rows left out.
--
-- Changes no row: additive.

alter table public.extraction_usage add column given_back_at timestamptz;

-- Marks one extraction as given back. A second call for it, or an unknown row, is refused.
create function public.give_back_extraction(usage_id bigint) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.extraction_usage as u
  set given_back_at = now()
  where u.id = give_back_extraction.usage_id and u.given_back_at is null;
  if not found then
    raise exception 'no extraction % to give back', give_back_extraction.usage_id
      using errcode = 'P0002';
  end if;
end;
$$;

revoke all on function public.give_back_extraction(bigint) from public, anon, authenticated;
grant execute on function public.give_back_extraction(bigint) to service_role;

create or replace function public.begin_extraction(user_id uuid, configuration_id bigint default null)
returns table (
  plan text, provider text, model text, available boolean, photo_limit integer, period text,
  allowed boolean, prompt_version_id bigint, prompt text, usage_id bigint
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled record;
  admin boolean;
  version private.prompt_versions;
  config private.ai_configurations;
  usable boolean;
  used bigint;
  permitted boolean := false;
  usage bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended(begin_extraction.user_id::text, 1));
  select * into entitled from private.entitlement_of(begin_extraction.user_id);
  if not found then
    return;
  end if;
  admin := exists (select from private.admins as a where a.user_id = begin_extraction.user_id);
  if begin_extraction.configuration_id is not null then
    if not admin then
      return;
    end if;
    select c.* into config from private.ai_configurations as c
      where c.id = begin_extraction.configuration_id
        and exists (select from private.ai_configuration_labels as l
          where l.configuration_id = c.id);
  else
    select c.* into config
    from private.ai_configuration_labels as l
    join private.ai_configurations as c on c.id = l.configuration_id
    where l.plan = entitled.plan and (l.label = 'active' or (l.label = 'test' and admin))
    order by l.label = 'test' desc
    limit 1;
  end if;
  if not found then
    return;
  end if;
  select v.* into version from private.prompt_versions as v where v.id = config.prompt_version_id;
  if not found then
    return;
  end if;
  usable := exists (select from private.provider_keys as k where k.provider = config.provider);
  if usable then
    select count(*) into used from public.extraction_usage as u
      where u.user_id = begin_extraction.user_id and u.created_at >= entitled.period_start and u.given_back_at is null;
    permitted := used < entitled.amount or private.unlimited(begin_extraction.user_id);
  end if;
  if permitted then
    insert into public.extraction_usage (user_id) values (begin_extraction.user_id)
      returning id into usage;
    insert into private.extraction_calls (usage_id, plan, provider, model, prompt_version_id)
      values (usage, entitled.plan, config.provider, config.model, version.id);
  end if;
  return query select entitled.plan, config.provider, config.model, usable, entitled.amount,
    private.quota_period(entitled.quota), permitted, version.id, version.text, usage;
end;
$$;

create or replace function public.extraction_allowance()
returns table (photo_limit integer, period text, used integer)
language sql
stable
security definer
set search_path = ''
as $$
  select case when private.unlimited((select auth.uid())) then null else e.amount end,
    private.quota_period(e.quota),
    (select count(*) from public.extraction_usage as u
      where u.user_id = (select auth.uid()) and u.created_at >= e.period_start and u.given_back_at is null)::integer
  from private.entitlement_of((select auth.uid())) as e
  where (select auth.uid()) is not null
$$;

create or replace function public.my_plan()
returns table (
  plan text, source text, ends_at timestamptz, renews boolean, photo_limit integer, period text,
  used integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select case when e.plan = 'special' then 'max' else e.plan end,
    s.source, s.ends_at, s.renews,
    case when private.unlimited((select auth.uid())) then null else e.amount end,
    private.quota_period(e.quota),
    (select count(*) from public.extraction_usage as u
      where u.user_id = (select auth.uid()) and u.created_at >= e.period_start and u.given_back_at is null)::integer
  from private.entitlement_of((select auth.uid())) as e
  cross join lateral private.grant_source((select auth.uid())) as s
  where (select auth.uid()) is not null
$$;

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
  select e.plan, e.version_id, e.quota, e.amount, c.provider, c.model,
    case when e.plan is not null then (select count(*) from public.extraction_usage as x
      where x.user_id = u.id and x.created_at >= e.period_start and x.given_back_at is null)::integer end,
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
