-- The admin area's counts, failures and test accounts (ADR 0296): new `admin_daily_activity`,
-- `admin_failures` and `admin_set_test_account` with `private.test_accounts`; `admin_users` takes
-- a sort, a limit filter and whether to list test accounts and answers this month's photos, the
-- limit reached and the mark; `admin_user` answers the linked sign-in providers and the mark;
-- `admin_audit_log` takes one user; and the people counts leave test accounts out.
--
-- Changes no row: additive for the deployed web, whose calls keep their parameters and columns.
--
-- Revert: drop `admin_daily_activity(text, integer)`, `admin_failures(timestamptz, integer)` and
-- `admin_set_test_account(uuid, boolean)`; drop `admin_users`, `admin_user` and `admin_audit_log`
-- and recreate them as 20261111120000_admin_plan_source.sql, 20261019230000_drop_review_state_tombstones.sql
-- and 20261019120000_admin.sql define them, each with its revoke and grant; replace
-- `admin_overview` and `admin_week_activity` with their earlier bodies; then drop
-- `private.test_accounts` and the index `private.admin_audit_target`.

-- The accounts an admin marked as made for testing. A mark changes no role, plan or limit.
create table private.test_accounts (
  user_id uuid primary key references auth.users on delete cascade,
  marked_by uuid references auth.users on delete set null,
  marked_at timestamptz not null default now()
);

create index test_accounts_marked_by on private.test_accounts (marked_by);

alter table private.test_accounts enable row level security;
revoke all on private.test_accounts from public, anon, authenticated, service_role;

create index admin_audit_target on private.admin_audit (target_kind, target_id, id);

-- Marks or unmarks [user_id] as a test account and records it, returning true; false, recording
-- nothing, when it is already so or no user has that id.
create function public.admin_set_test_account(user_id uuid, test boolean) returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  user_email text;
begin
  select coalesce(u.email, '') into user_email from auth.users as u
    where u.id = admin_set_test_account.user_id and not u.is_anonymous;
  if not found then
    return false;
  end if;
  if admin_set_test_account.test then
    insert into private.test_accounts (user_id, marked_by)
      values (admin_set_test_account.user_id, caller)
      on conflict on constraint test_accounts_pkey do nothing;
  else
    delete from private.test_accounts as t where t.user_id = admin_set_test_account.user_id;
  end if;
  if not found then
    return false;
  end if;
  perform private.audit(
    case when admin_set_test_account.test then 'mark_test_account' else 'unmark_test_account' end,
    'user', admin_set_test_account.user_id::text, jsonb_build_object('email', user_email));
  return true;
end;
$$;

-- New and studying users on each study day in [time_zone]: the last [days] (1 to 90) and as many
-- before them, to compare against, oldest first, a day without any at 0. Test accounts are left out.
create function public.admin_daily_activity(time_zone text, days integer default 7)
returns table (day date, new_users bigint, studied_users bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  span integer := 2 * least(greatest(coalesce(admin_daily_activity.days, 7), 1), 90);
  shift interval;
  today date;
  first_day date;
  since timestamptz;
  until timestamptz;
begin
  perform private.require_admin();
  shift := make_interval(hours => public.study_day_start_hour());
  today := ((now() at time zone admin_daily_activity.time_zone) - shift)::date;
  first_day := today - (span - 1);
  since := (first_day::timestamp + shift) at time zone admin_daily_activity.time_zone;
  until := ((today + 1)::timestamp + shift) at time zone admin_daily_activity.time_zone;
  return query
  with joined as (
    select ((u.created_at at time zone admin_daily_activity.time_zone) - shift)::date as study_day,
      count(*) as n
    from auth.users as u
    where not u.is_anonymous and u.created_at >= since
      and not exists (select from private.test_accounts as t where t.user_id = u.id)
    group by 1
  ), studied as (
    select d.study_day, count(*) as n
    from (
      select distinct r.user_id,
        ((r.reviewed_at at time zone admin_daily_activity.time_zone) - shift)::date as study_day
      from public.reviews as r
      where r.reviewed_at >= since and r.reviewed_at < until
    ) as d
    where not exists (select from private.test_accounts as t where t.user_id = d.user_id)
    group by d.study_day
  )
  select first_day + i, coalesce(j.n, 0), coalesce(s.n, 0)
  from generate_series(0, span - 1) as i
  left join joined as j on j.study_day = first_day + i
  left join studied as s on s.study_day = first_day + i
  order by i;
end;
$$;

-- The failed model calls of the last 90 days before [before], newest first, a page of [page_size]
-- (1 to 100): when, the plan and the kind alone, with no user, text or photo. A call still without
-- an outcome after 15 minutes is `..._unrecorded`.
create function public.admin_failures(before timestamptz default null, page_size integer default 50)
returns table (occurred_at timestamptz, plan text, kind text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  size integer := least(greatest(coalesce(admin_failures.page_size, 50), 1), 100);
  since timestamptz := now() - interval '90 days';
  upto timestamptz := coalesce(admin_failures.before, 'infinity');
  settled timestamptz := now() - interval '15 minutes';
begin
  perform private.require_admin();
  return query
  select f.occurred_at, f.plan, f.kind
  from (
    (select u.created_at as occurred_at, c.plan, 'photo_' || coalesce(c.outcome, 'unrecorded') as kind
      from private.extraction_calls as c
      join public.extraction_usage as u on u.id = c.usage_id
      where u.created_at >= since and u.created_at < upto
        and (c.outcome in ('invalid_output', 'model_error')
          or (c.outcome is null and u.created_at < settled))
      order by u.created_at desc
      limit size)
    union all
    (select m.created_at, m.plan, 'assistant_' || coalesce(m.outcome, 'unrecorded')
      from private.assistant_messages as m
      where m.created_at >= since and m.created_at < upto
        and (m.outcome in ('depth_limit', 'time_limit', 'model_error', 'cut')
          or (m.outcome is null and m.created_at < settled))
      order by m.created_at desc
      limit size)
    union all
    (select s.created_at, s.plan, 'photo_read_' || coalesce(s.outcome, 'unrecorded')
      from private.assistant_job_steps as s
      where s.created_at >= since and s.created_at < upto
        and (s.outcome in ('cut', 'model_error', 'time_limit', 'unreadable')
          or (s.outcome is null and s.created_at < settled))
      order by s.created_at desc
      limit size)
  ) as f
  order by f.occurred_at desc
  limit size;
end;
$$;

-- Whether [user_id]'s photos of its plan's current period, given-back ones apart, reached the
-- plan's amount; false for a plan without a limit or without photos.
create function private.photo_limit_reached(user_id uuid) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select e.quota <> 'none' and e.amount > 0 and (
      select count(*) from public.extraction_usage as x
      where x.user_id = photo_limit_reached.user_id and x.created_at >= e.period_start
        and x.given_back_at is null
    ) >= e.amount
    from private.entitlement_of(photo_limit_reached.user_id) as e
  ), false);
$$;

revoke all on function private.photo_limit_reached(uuid) from public, anon, authenticated;

drop function public.admin_users(text, text, text, integer, integer);

-- A page of users as 20261111120000_admin_plan_source.sql returns it, sorted by [sort]: `joined`,
-- newest account first, or `studied`, latest answer first and never last. [at_limit] keeps those
-- whose photos of the plan's period, given-back ones apart, reached its amount. A test account is
-- listed only with [test_accounts]. After `store_renews` come the photos counted this calendar
-- month in Seoul, whether the limit is reached and the mark.
--
-- A plan is resolved per user by `private.entitlement_of`, which over 10,000 users took past half a
-- second, so it runs only where it can change an answer: an account with no grant that is no admin
-- is Free, and a user with fewer counted photos this month than any plan's amount has reached none.
create function public.admin_users(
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
    (select count(*) from public.extraction_usage as x
      where x.user_id = c.id and x.created_at >= month_start and x.given_back_at is null),
    private.photo_limit_reached(c.id), c.test
  from chosen as c
  cross join lateral private.grant_source(c.id) as s
  order by c.studied_at desc nulls last, c.created_at desc, c.id;
end;
$$;

drop function public.admin_user(uuid);

-- One user as 20261019230000_drop_review_state_tombstones.sql returns it, with every sign-in
-- provider linked to it, earliest first, and the test mark.
create function public.admin_user(user_id uuid)
returns table (
  id uuid,
  email text,
  created_at timestamptz,
  last_answer_at timestamptz,
  decks bigint,
  cards bigint,
  extractions_today bigint,
  admin boolean,
  providers text[],
  test boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select u.id, u.email::text, u.created_at,
    (select max(r.reviewed_at) from public.reviews as r
      where r.user_id = u.id),
    (select count(*) from public.decks as d where d.user_id = u.id and d.deleted_at is null),
    (select count(*) from public.cards as c
      join public.decks as d on d.user_id = c.user_id and d.id = c.deck_id and d.deleted_at is null
      where c.user_id = u.id and c.deleted_at is null),
    (select count(*) from public.extraction_usage as e
      where e.user_id = u.id and e.created_at >= date_trunc('day', now(), 'UTC')),
    exists (select from private.admins as a where a.user_id = u.id),
    array(select i.provider from auth.identities as i where i.user_id = u.id
      order by i.created_at, i.provider),
    exists (select from private.test_accounts as t where t.user_id = u.id)
  from auth.users as u
  where u.id = admin_user.user_id;
end;
$$;

drop function public.admin_audit_log(bigint, integer);

-- The log as 20261019120000_admin.sql reads it, newest first, or with [target_user] that user's
-- entries alone.
create function public.admin_audit_log(
  before bigint default null, page_size integer default 100, target_user uuid default null
)
returns table (
  id bigint,
  created_at timestamptz,
  admin_email text,
  action text,
  target_kind text,
  target_id text,
  detail jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select l.id, l.created_at, l.admin_email, l.action, l.target_kind, l.target_id, l.detail
  from private.admin_audit as l
  where (admin_audit_log.before is null or l.id < admin_audit_log.before)
    and (admin_audit_log.target_user is null
      or (l.target_kind = 'user' and l.target_id = admin_audit_log.target_user::text))
  order by l.id desc
  limit least(greatest(admin_audit_log.page_size, 1), 500);
end;
$$;

-- admin_overview and admin_week_activity, leaving test accounts out of every count of people.
-- Extractions, which cost money, stay counted.
create or replace function public.admin_overview(today_start timestamptz, week_start timestamptz)
returns table (
  users bigint,
  new_users_7d bigint,
  new_users_30d bigint,
  studied_today bigint,
  studied_7d bigint,
  extractions_today bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select
    (select count(*) from auth.users as u where not u.is_anonymous
      and not exists (select from private.test_accounts as t where t.user_id = u.id)),
    (select count(*) from auth.users as u
      where not u.is_anonymous and u.created_at >= now() - interval '7 days'
      and not exists (select from private.test_accounts as t where t.user_id = u.id)),
    (select count(*) from auth.users as u
      where not u.is_anonymous and u.created_at >= now() - interval '30 days'
      and not exists (select from private.test_accounts as t where t.user_id = u.id)),
    (select count(distinct r.user_id) from public.reviews as r
      where r.reviewed_at >= admin_overview.today_start
      and not exists (select from private.test_accounts as t where t.user_id = r.user_id)),
    (select count(distinct r.user_id) from public.reviews as r
      where r.reviewed_at >= admin_overview.week_start
      and not exists (select from private.test_accounts as t where t.user_id = r.user_id)),
    (select count(*) from public.extraction_usage as e
      where e.created_at >= date_trunc('day', now(), 'UTC'));
end;
$$;

create or replace function public.admin_week_activity(time_zone text)
returns table (
  new_users_this bigint,
  new_users_last bigint,
  studied_this bigint,
  studied_last bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  shift interval;
  today date;
  this_start timestamptz;
  last_start timestamptz;
begin
  perform private.require_admin();
  shift := make_interval(hours => public.study_day_start_hour());
  today := ((now() at time zone admin_week_activity.time_zone) - shift)::date;
  this_start := ((today - 6)::timestamp + shift) at time zone admin_week_activity.time_zone;
  last_start := ((today - 13)::timestamp + shift) at time zone admin_week_activity.time_zone;
  return query
  select
    (select count(*) from auth.users as u
      where not u.is_anonymous and u.created_at >= this_start and not exists (select from private.test_accounts as t where t.user_id = u.id)),
    (select count(*) from auth.users as u
      where not u.is_anonymous and u.created_at >= last_start and u.created_at < this_start
        and not exists (select from private.test_accounts as t where t.user_id = u.id)),
    (select count(*) from (
      select distinct r.user_id,
        ((r.reviewed_at at time zone admin_week_activity.time_zone) - shift)::date as study_day
      from public.reviews as r
      where r.reviewed_at >= this_start and not exists (select from private.test_accounts as t where t.user_id = r.user_id)
    ) as days),
    (select count(*) from (
      select distinct r.user_id,
        ((r.reviewed_at at time zone admin_week_activity.time_zone) - shift)::date as study_day
      from public.reviews as r
      where r.reviewed_at >= last_start and r.reviewed_at < this_start
        and not exists (select from private.test_accounts as t where t.user_id = r.user_id)
    ) as days);
end;
$$;

revoke all on function public.admin_set_test_account(uuid, boolean) from public, anon;
grant execute on function public.admin_set_test_account(uuid, boolean) to authenticated;
revoke all on function public.admin_daily_activity(text, integer) from public, anon;
grant execute on function public.admin_daily_activity(text, integer) to authenticated;
revoke all on function public.admin_failures(timestamptz, integer) from public, anon;
grant execute on function public.admin_failures(timestamptz, integer) to authenticated;
revoke all on function public.admin_users(text, text, text, integer, integer, text, boolean, boolean) from public, anon;
grant execute on function public.admin_users(text, text, text, integer, integer, text, boolean, boolean) to authenticated;
revoke all on function public.admin_user(uuid) from public, anon;
grant execute on function public.admin_user(uuid) to authenticated;
revoke all on function public.admin_audit_log(bigint, integer, uuid) from public, anon;
grant execute on function public.admin_audit_log(bigint, integer, uuid) to authenticated;
