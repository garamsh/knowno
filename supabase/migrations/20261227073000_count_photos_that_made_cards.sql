-- A photo that made no cards does not count against its plan's limit (ADR 0309): one whose call
-- ended `no_cards`, `invalid_output` or `model_error`, a timeout among them, one given back
-- (ADR 0268), and one left without an outcome for 5 minutes, whose request was stopped. A user is
-- given back at most 10 photos a calendar month on Free and 50 on another plan; past that a photo
-- counts whatever became of it. `private.photos_counted` holds the rule, and each function counting
-- a limit's use is its latest definition reading it. Every row and call record stays, so the spend
-- stays counted.
--
-- Changes no row: additive.
--
-- Revert, run once against production: `select private.revert_photos_counted();`, then
-- `drop function private.revert_photos_counted();`. It makes `private.photos_counted` count every
-- photo but those given back, as 20261113000000_extraction_give_back.sql did.

-- The photos of [user_id] on [plan] that count against its limit since [since], the start of a
-- month or of a day in it.
create function private.photos_counted(user_id uuid, plan text, since timestamptz) returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from (
    select p.created_at, p.returned,
      row_number() over (partition by p.returned order by p.created_at, p.id) as nth
    from (
      select u.id, u.created_at,
        u.given_back_at is not null
          or coalesce(c.outcome in ('no_cards', 'invalid_output', 'model_error'), false)
          -- A request runs 300 s at most (server.md), so none is still reading by then.
          or (c.usage_id is not null and c.outcome is null
            and u.created_at < now() - interval '5 minutes') as returned
      from public.extraction_usage as u
      left join private.extraction_calls as c on c.usage_id = u.id
      where u.user_id = photos_counted.user_id
        and u.created_at >= date_trunc('month', photos_counted.since, 'Asia/Seoul')
    ) as p
  ) as r
  where r.created_at >= photos_counted.since
    and not (r.returned and r.nth <= case photos_counted.plan when 'free' then 10 else 50 end);
$$;

revoke all on function private.photos_counted(uuid, text, timestamptz)
  from public, anon, authenticated;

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
  used integer;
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
    used := private.photos_counted(
      begin_extraction.user_id, entitled.plan, entitled.period_start);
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
    private.photos_counted((select auth.uid()), e.plan, e.period_start)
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
    private.photos_counted((select auth.uid()), e.plan, e.period_start)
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

create or replace function private.photo_limit_reached(user_id uuid) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select e.quota <> 'none' and e.amount > 0
      and private.photos_counted(photo_limit_reached.user_id, e.plan, e.period_start) >= e.amount
    from private.entitlement_of(photo_limit_reached.user_id) as e
  ), false);
$$;

create or replace function public.admin_users(
  query text default '',
  plan text default null,
  status text default null,
  page_size integer default 20,
  page_offset integer default 0,
  sort text default 'joined',
  at_limit boolean default false,
  test_accounts boolean default false
)
returns table (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_answer_at timestamptz,
  decks bigint,
  cards bigint,
  user_plan text,
  admin boolean,
  suspended boolean,
  total bigint,
  source text,
  store_ends_at timestamptz,
  store_renews boolean,
  month_photos bigint,
  limit_reached boolean,
  test boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  needle text := lower(btrim(coalesce(admin_users.query, '')));
  month_start timestamptz :=
    date_trunc('month', now() at time zone 'Asia/Seoul') at time zone 'Asia/Seoul';
  least_amount integer;
begin
  perform private.require_admin();
  select min(v.amount) into least_amount from private.plan_versions as v where v.amount > 0;
  return query
  with found as (
    select u.id, u.email::text as email, u.created_at,
      case
        when exists (select from private.admins as a where a.user_id = u.id)
          or exists (select from private.user_plans as p where p.user_id = u.id)
          or exists (select from private.store_grants as g where g.user_id = u.id)
          then (select e.plan from private.entitlement_of(u.id) as e)
        else 'free'
      end as user_plan,
      exists (select from private.admins as a where a.user_id = u.id) as admin,
      exists (select from private.suspensions as s where s.user_id = u.id) as suspended,
      exists (select from private.test_accounts as t where t.user_id = u.id) as test
    from auth.users as u
    where not u.is_anonymous
      and (needle = '' or strpos(lower(u.email), needle) > 0)
  ), matched as (
    select f.*,
      case when admin_users.sort = 'studied'
        then (select max(r.reviewed_at) from public.reviews as r where r.user_id = f.id)
      end as studied_at
    from found as f
    where (admin_users.plan is null or f.user_plan = admin_users.plan)
      and (admin_users.status is null
        or (admin_users.status = 'suspended' and f.suspended)
        or (admin_users.status = 'active' and not f.suspended))
      and (coalesce(admin_users.test_accounts, false) or not f.test)
      and case
        when not coalesce(admin_users.at_limit, false) then true
        when (select count(*) from public.extraction_usage as x
          where x.user_id = f.id and x.created_at >= month_start and x.given_back_at is null)
          < least_amount then false
        else private.photo_limit_reached(f.id)
      end
  ), chosen as (
    select m.*, count(*) over () as total
    from matched as m
    order by m.studied_at desc nulls last, m.created_at desc, m.id
    limit least(greatest(admin_users.page_size, 1), 100)
    offset greatest(admin_users.page_offset, 0)
  )
  select c.id, c.email, c.created_at,
    (select max(r.reviewed_at) from public.reviews as r where r.user_id = c.id),
    (select count(*) from public.decks as d where d.user_id = c.id and d.deleted_at is null),
    (select count(*) from public.cards as k
      join public.decks as d on d.user_id = k.user_id and d.id = k.deck_id and d.deleted_at is null
      where k.user_id = c.id and k.deleted_at is null),
    c.user_plan, c.admin, c.suspended, c.total,
    s.source, s.ends_at, s.renews,
    private.photos_counted(c.id, c.user_plan, month_start)::bigint,
    private.photo_limit_reached(c.id), c.test
  from chosen as c
  cross join lateral private.grant_source(c.id) as s
  order by c.studied_at desc nulls last, c.created_at desc, c.id;
end;
$$;

-- The revert in the header.
create function private.revert_photos_counted() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  create or replace function private.photos_counted(user_id uuid, plan text, since timestamptz)
  returns integer
  language sql
  stable
  security definer
  set search_path = ''
  as $fn$
    select count(*)::integer from public.extraction_usage as u
    where u.user_id = photos_counted.user_id and u.created_at >= photos_counted.since
      and u.given_back_at is null;
  $fn$;
end;
$revert$;

revoke all on function private.revert_photos_counted() from public, anon, authenticated;
