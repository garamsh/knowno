-- An admin gives one user Plus (plan `pro`; `max` is 프로) for some days, or photos until a month's
-- end (ADR 0308). A gift is a
-- row of `private.gifts`, apart from the admin's grant and the store's, and stops at its end by
-- itself: `private.live_grant` reads a live Plus gift below both grants. A photo read while a gift
-- gives Plus counts against no other plan's limit, and a photo past the plan's limit is drawn from a
-- live photo gift, the one ending first. 스페셜, which has no limit, gets a daily safety cap of 300
-- photos and 3,000,000 말랑이 tokens, recorded once a day per user when it is reached.
--
-- Changes one row of an existing table: 스페셜's daily token budget, from none to 3,000,000.
--
-- Revert, run once against production: `select private.revert_gifts();`, then
-- `drop function private.revert_gifts();`. It takes back every live gift, lifts the safety cap and
-- closes giving; the tables, the records and the functions stay, reading no live gift.

create table private.gifts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users on delete cascade,
  kind text not null check (kind in ('plus', 'photos')),
  -- Days of Plus, or photos.
  amount integer not null
    check (amount >= 1 and amount <= case kind when 'plus' then 31 else 200 end),
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  -- The Plus terms in force when the gift was given.
  version_id bigint references private.plan_versions,
  reason text not null check (char_length(btrim(reason)) between 1 and 500),
  -- The caller's number for the request, so one sent twice gives once.
  request_id uuid not null unique,
  given_by uuid references auth.users on delete set null,
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  seen_at timestamptz,
  check ((kind = 'plus') = (version_id is not null))
);
create index gifts_user_id on private.gifts (user_id);
create index gifts_given_by on private.gifts (given_by);
create index gifts_version_id on private.gifts (version_id);
alter table private.gifts enable row level security;
revoke all on table private.gifts from public, anon, authenticated, service_role;

alter table private.extraction_calls
  add column plus_gift_id bigint references private.gifts on delete set null,
  add column photo_gift_id bigint references private.gifts on delete set null;
create index extraction_calls_plus_gift_id on private.extraction_calls (plus_gift_id)
  where plus_gift_id is not null;
create index extraction_calls_photo_gift_id on private.extraction_calls (photo_gift_id)
  where photo_gift_id is not null;

-- The most a plan with no limit may use in a day.
create table private.safety_caps (
  kind text primary key check (kind in ('photos_per_day')),
  amount integer not null check (amount > 0)
);
alter table private.safety_caps enable row level security;
revoke all on table private.safety_caps from public, anon, authenticated, service_role;
insert into private.safety_caps (kind, amount) values ('photos_per_day', 300);

update private.assistant_token_budgets set daily_tokens = 3000000
  where plan = 'special' and daily_tokens is null;

-- When a Plus gift of [days] starting at [starts_at] ends: a midnight in Seoul, [days] days after
-- the day it starts on, that day itself not counted unless the gift starts as it begins.
create function private.gift_end(starts_at timestamptz, days integer) returns timestamptz
language sql
stable
set search_path = ''
as $$
  select ((date_trunc('day', gift_end.starts_at at time zone 'Asia/Seoul')
    + make_interval(days => gift_end.days + case
        when gift_end.starts_at at time zone 'Asia/Seoul'
          = date_trunc('day', gift_end.starts_at at time zone 'Asia/Seoul') then 0
        else 1 end))) at time zone 'Asia/Seoul';
$$;

-- The Plus gift [user_id] is in now, or null.
create function private.live_plus_gift(user_id uuid) returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select g.id from private.gifts as g
  where g.user_id = live_plus_gift.user_id and g.kind = 'plus' and g.revoked_at is null
    and g.starts_at <= now() and g.ends_at > now()
  order by g.starts_at, g.id
  limit 1;
$$;

-- The grant [user_id] holds now, as 20261227075000_store_renewal_leeway.sql picks it, a live Plus
-- gift standing below the admin's and the store's grant of the same plan.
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
    union all
    select 'gift', -1, 'pro', f.starts_at, f.version_id, f.ends_at, false
    from private.gifts as f
    where f.id = private.live_plus_gift(live_grant.user_id)
  ) as g
  order by case g.plan when 'special' then 3 when 'max' then 2 else 1 end desc, g.tie desc
  limit 1;
$$;

-- As 20261111120000_admin_plan_source.sql, a gift answered as `admin`: the apps in use read no
-- source they do not know.
create or replace function private.grant_source(user_id uuid)
returns table (source text, ends_at timestamptz, renews boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select
    case
      when a.v then 'admin'
      when g.source = 'store' then 'store'
      when g.plan = 'special' then 'unlimited'
      when g.source in ('admin', 'gift') then 'admin'
      else 'none'
    end,
    case when g.source = 'store' and not a.v then g.ends_at end,
    case when g.source = 'store' and not a.v then g.renews end
  from (select exists (
    select from private.admins as m where m.user_id = grant_source.user_id) as v) as a
  left join lateral private.live_grant(grant_source.user_id) as g on true;
$$;

-- [user_id]'s photos since [since] that 20261227073000_count_photos_that_made_cards.sql's rule
-- counts on [plan], each with the gift it was read under or drawn from.
create function private.photo_uses(user_id uuid, plan text, since timestamptz)
returns table (created_at timestamptz, plus_gift_id bigint, photo_gift_id bigint)
language sql
stable
security definer
set search_path = ''
as $$
  select r.created_at, r.plus_gift_id, r.photo_gift_id
  from (
    select p.created_at, p.returned, p.plus_gift_id, p.photo_gift_id,
      row_number() over (
        partition by date_trunc('month', p.created_at, 'Asia/Seoul'), p.returned
        order by p.created_at, p.id) as nth
    from (
      select u.id, u.created_at, c.plus_gift_id, c.photo_gift_id,
        u.given_back_at is not null
          or coalesce(c.outcome in ('no_cards', 'invalid_output', 'model_error'), false)
          -- A request ends in about 135 s (ADR 0130); an outcome recorded later counts by itself.
          or (c.usage_id is not null and c.outcome is null
            and u.created_at < now() - interval '5 minutes') as returned
      from public.extraction_usage as u
      left join private.extraction_calls as c on c.usage_id = u.id
      where u.user_id = photo_uses.user_id
        and u.created_at >= date_trunc('month', photo_uses.since, 'Asia/Seoul')
    ) as p
  ) as r
  where r.created_at >= photo_uses.since
    and not (r.returned and r.nth <= case photo_uses.plan when 'free' then 10 else 50 end);
$$;

-- The photos of [user_id] on [plan] that count against its limit since [since]: not one read while a
-- gift gave Plus, unless the user is in such a gift now, and not one drawn from a photo gift that has
-- ended or was taken back.
create or replace function private.photos_counted(user_id uuid, plan text, since timestamptz)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from private.photo_uses(photos_counted.user_id, photos_counted.plan, photos_counted.since) as u
  left join private.gifts as g on g.id = u.photo_gift_id
  where (u.plus_gift_id is null
      or exists (select from private.live_grant(photos_counted.user_id) as l
        where l.source = 'gift'))
    and (g.id is null or (g.revoked_at is null and g.ends_at > now()));
$$;

-- Each live photo gift of [user_id] with the photos drawn from it, and how many of those
-- private.photos_counted counts since [since].
create function private.live_photo_gifts(user_id uuid, plan text, since timestamptz)
returns table (id bigint, amount integer, ends_at timestamptz, drawn integer, counted integer)
language sql
stable
security definer
set search_path = ''
as $$
  select g.id, g.amount, g.ends_at, count(u.photo_gift_id)::integer,
    (count(u.photo_gift_id) filter (where u.created_at >= live_photo_gifts.since
      and (u.plus_gift_id is null
        or exists (select from private.live_grant(live_photo_gifts.user_id) as l
          where l.source = 'gift'))))::integer
  from private.gifts as g
  left join lateral (
    select x.created_at, x.plus_gift_id, x.photo_gift_id
    from private.photo_uses(live_photo_gifts.user_id, live_photo_gifts.plan,
      date_trunc('month', g.starts_at, 'Asia/Seoul')) as x
    where x.photo_gift_id = g.id
  ) as u on true
  where g.user_id = live_photo_gifts.user_id and g.kind = 'photos' and g.revoked_at is null
    and g.starts_at <= now() and g.ends_at > now()
  group by g.id;
$$;

-- The limit [user_id]'s counted photos are held against: the plan's [amount] with no live photo gift.
-- With one, the larger of [amount] and the photos counted against the plan since [since], so that a
-- gift to a user already past the plan's amount is theirs to use, and what the live photo gifts hold,
-- less what was drawn from them and is not among the photos counted since [since].
create function private.photo_limit(user_id uuid, plan text, amount integer, since timestamptz)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select case when count(*) = 0 then photo_limit.amount
    else greatest(photo_limit.amount,
        private.photos_counted(photo_limit.user_id, photo_limit.plan, photo_limit.since)
          - sum(g.counted)::integer)
      + sum(greatest(g.amount - (g.drawn - g.counted), 0))::integer
    end
  from private.live_photo_gifts(photo_limit.user_id, photo_limit.plan, photo_limit.since) as g;
$$;

-- Records that [user_id], whose plan has no limit, reached the safety cap [kind], once a day.
create function private.note_safety_cap(user_id uuid, kind text, cap bigint) returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.admin_audit (admin_id, admin_email, action, target_kind, target_id, detail)
  select null, 'server', 'safety_cap_reached', 'user', u.id::text,
    jsonb_build_object('email', u.email, 'kind', note_safety_cap.kind, 'cap', note_safety_cap.cap)
  from auth.users as u
  where u.id = note_safety_cap.user_id
    and not exists (select from private.admin_audit as a
      where a.action = 'safety_cap_reached' and a.target_id = u.id::text
        and a.detail ->> 'kind' = note_safety_cap.kind
        and a.created_at >= date_trunc('day', now(), 'Asia/Seoul'));
$$;

revoke all on function
  private.gift_end(timestamptz, integer),
  private.live_plus_gift(uuid),
  private.photo_uses(uuid, text, timestamptz),
  private.live_photo_gifts(uuid, text, timestamptz),
  private.photo_limit(uuid, text, integer, timestamptz),
  private.note_safety_cap(uuid, text, bigint)
  from public, anon, authenticated;

-- As 20261227073000_count_photos_that_made_cards.sql, with gifts and the safety cap.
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
  quota_limit integer;
  period_name text;
  cap integer;
  drawn_from bigint;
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
  quota_limit := entitled.amount;
  period_name := private.quota_period(entitled.quota);
  if usable then
    used := private.photos_counted(
      begin_extraction.user_id, entitled.plan, entitled.period_start);
    if private.unlimited(begin_extraction.user_id) then
      select s.amount into cap from private.safety_caps as s where s.kind = 'photos_per_day';
      permitted := cap is null or (select count(*) from public.extraction_usage as u
        where u.user_id = begin_extraction.user_id
          and u.created_at >= date_trunc('day', now(), 'Asia/Seoul')) < cap;
      if not permitted then
        quota_limit := cap;
        period_name := 'day';
        perform private.note_safety_cap(begin_extraction.user_id, 'photos', cap);
      end if;
    else
      quota_limit := private.photo_limit(
        begin_extraction.user_id, entitled.plan, entitled.amount, entitled.period_start);
      -- The plan's own photos are used first, then the gift's ending first.
      permitted := used - (select coalesce(sum(g.counted), 0)
          from private.live_photo_gifts(
            begin_extraction.user_id, entitled.plan, entitled.period_start) as g)
        < entitled.amount;
      if not permitted then
        select g.id into drawn_from
        from private.live_photo_gifts(
          begin_extraction.user_id, entitled.plan, entitled.period_start) as g
        where g.drawn < g.amount
        order by g.ends_at, g.id
        limit 1;
        permitted := found;
      end if;
    end if;
  end if;
  if permitted then
    insert into public.extraction_usage (user_id) values (begin_extraction.user_id)
      returning id into usage;
    insert into private.extraction_calls
      (usage_id, plan, provider, model, prompt_version_id, plus_gift_id, photo_gift_id)
      values (usage, entitled.plan, config.provider, config.model, version.id,
        (select private.live_plus_gift(begin_extraction.user_id)
          from private.live_grant(begin_extraction.user_id) as l where l.source = 'gift'),
        drawn_from);
  end if;
  return query select entitled.plan, config.provider, config.model, usable, quota_limit,
    period_name, permitted, version.id, version.text, usage;
end;
$$;

create or replace function public.extraction_allowance()
returns table (photo_limit integer, period text, used integer)
language sql
stable
security definer
set search_path = ''
as $$
  select case when private.unlimited((select auth.uid())) then null
      else private.photo_limit((select auth.uid()), e.plan, e.amount, e.period_start) end,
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
    case when private.unlimited((select auth.uid())) then null
      else private.photo_limit((select auth.uid()), e.plan, e.amount, e.period_start) end,
    private.quota_period(e.quota),
    private.photos_counted((select auth.uid()), e.plan, e.period_start)
  from private.entitlement_of((select auth.uid())) as e
  cross join lateral private.grant_source((select auth.uid())) as s
  where (select auth.uid()) is not null
$$;

create or replace function private.photo_limit_reached(user_id uuid) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select e.quota <> 'none' and (e.amount > 0 or exists (select from private.gifts as f
        where f.user_id = photo_limit_reached.user_id and f.kind = 'photos'
          and f.revoked_at is null and f.ends_at > now()))
      and private.photos_counted(photo_limit_reached.user_id, e.plan, e.period_start) >= private.photo_limit(
          photo_limit_reached.user_id, e.plan, e.amount, e.period_start)
    from private.entitlement_of(photo_limit_reached.user_id) as e
  ), false);
$$;

-- As 20261227073000_count_photos_that_made_cards.sql, a user in a Plus gift read as on its plan.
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
          or private.live_plus_gift(u.id) is not null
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
          where x.user_id = f.id and x.created_at >= month_start)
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

-- As 20261105090000_assistant_tokens.sql, recording 스페셜's cap when it is reached.
create or replace function public.begin_assistant_message(user_id uuid)
returns table (
  plan text, configuration_id bigint, provider text, model text, prompt_version_id bigint,
  prompt text, web_search boolean, max_searches integer, reasoning_effort text,
  available boolean, token_budget bigint, tokens_used bigint, busy boolean, allowed boolean,
  message_id bigint
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled text;
  admin boolean;
  config private.assistant_configurations;
  instructions text;
  budget bigint;
  usable boolean;
  charged bigint;
  running boolean;
  permitted boolean := false;
  message bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended(begin_assistant_message.user_id::text, 7));
  select e.plan into entitled from private.entitlement_of(begin_assistant_message.user_id) as e;
  if not found then
    return;
  end if;
  admin := exists (
    select from private.admins as a where a.user_id = begin_assistant_message.user_id);
  select c.* into config
  from private.assistant_configuration_labels as l
  join private.assistant_configurations as c on c.id = l.configuration_id
  where l.plan = entitled and (l.label = 'active' or (l.label = 'test' and admin))
  order by l.label = 'test' desc
  limit 1;
  if not found then
    return;
  end if;
  select b.daily_tokens into budget from private.assistant_token_budgets as b
    where b.plan = entitled;
  if not found then
    return;
  end if;
  select v.text into instructions from private.assistant_prompts as v
    where v.id = config.prompt_version_id;
  usable := exists (select from private.provider_keys as k where k.provider = config.provider);
  charged := private.assistant_tokens_today(begin_assistant_message.user_id);
  -- 150 s is past the turn's 120 s and its record: a message older than that and not recorded
  -- ended without one, and holds no one back.
  running := exists (select from private.assistant_messages as m
    where m.user_id = begin_assistant_message.user_id and m.outcome is null
      and m.created_at > now() - interval '150 seconds');
  permitted := usable and (budget is null or charged < budget) and not running;
  if entitled = 'special' and charged >= budget then
    perform private.note_safety_cap(begin_assistant_message.user_id, 'assistant_tokens', budget);
  end if;
  if permitted then
    insert into private.assistant_messages (user_id, plan, configuration_id)
      values (begin_assistant_message.user_id, entitled, config.id)
      returning id into message;
  end if;
  return query select entitled, config.id, config.provider, config.model,
    config.prompt_version_id, instructions, config.web_search, config.max_searches,
    config.reasoning_effort, usable,
    -- 스페셜 is shown no budget until it has reached the cap.
    case when entitled = 'special' and charged < budget then null else budget end,
    charged, running, permitted, message;
end;
$$;

-- As 20261227061000_assistant_reading_model.sql, recording 스페셜's cap when a photo job meets it.
create or replace function public.start_assistant_job(
  user_id uuid, job_id uuid, photo_ids uuid[], instructions text
)
returns table (outcome text, plan text, token_budget bigint, tokens_used bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled text;
  admin boolean;
  config private.assistant_configurations;
  budget bigint;
  charged bigint;
  verdict text;
  photo uuid;
  place integer := 0;
begin
  perform pg_advisory_xact_lock(hashtextextended(start_assistant_job.user_id::text, 7));
  select e.plan into entitled from private.entitlement_of(start_assistant_job.user_id) as e;
  if not found then
    return;
  end if;
  admin := exists (
    select from private.admins as a where a.user_id = start_assistant_job.user_id);
  select c.* into config
  from private.assistant_configuration_labels as l
  join private.assistant_configurations as c on c.id = l.configuration_id
  where l.plan = entitled and (l.label = 'active' or (l.label = 'test' and admin))
  order by l.label = 'test' desc
  limit 1;
  if not found then
    return;
  end if;
  select b.daily_tokens into budget from private.assistant_token_budgets as b
    where b.plan = entitled;
  if not found then
    return;
  end if;
  charged := private.assistant_tokens_today(start_assistant_job.user_id);
  if entitled = 'special' and charged >= budget then
    perform private.note_safety_cap(start_assistant_job.user_id, 'assistant_tokens', budget);
  end if;
  if not exists (select from private.provider_keys as k
    where k.provider = coalesce(config.reading_provider, config.provider)) then
    verdict := 'unavailable';
  elsif budget is not null and charged >= budget then
    verdict := 'rate_limited';
  elsif exists (select from private.assistant_jobs as j
      where j.user_id = start_assistant_job.user_id and j.status = 'running') then
    verdict := 'busy';
  elsif coalesce(cardinality(photo_ids), 0) not between 1 and 50
      or (select count(distinct p) from unnest(photo_ids) as p) <> cardinality(photo_ids)
      or array_position(photo_ids, null) is not null then
    verdict := 'bad_photos';
  elsif exists (select from unnest(photo_ids) as p
      where not exists (select from storage.objects as o
        where o.bucket_id = 'assistant-photos'
          and o.name = start_assistant_job.user_id::text || '/' || p::text)) then
    verdict := 'missing_photos';
  else
    verdict := 'started';
    insert into private.assistant_jobs (id, user_id, plan, configuration_id, instructions)
      values (start_assistant_job.job_id, start_assistant_job.user_id, entitled, config.id,
        start_assistant_job.instructions);
    foreach photo in array photo_ids loop
      place := place + 1;
      insert into private.assistant_job_photos (job_id, position, photo_id, message_id)
        values (start_assistant_job.job_id, place, photo,
          (select pgmq.send('assistant_photo_reads',
            jsonb_build_object('job_id', start_assistant_job.job_id, 'position', place))));
    end loop;
  end if;
  return query select verdict, entitled,
    case when entitled = 'special' and charged < budget then null else budget end, charged;
end;
$$;

-- As 20261105090000_assistant_tokens.sql, 스페셜 reading no budget: its safety cap is not an allowance.
create or replace function public.assistant_allowance()
returns table (token_budget bigint, tokens_used bigint, tokens_left bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  entitled text;
  charged bigint;
begin
  select e.plan into entitled from private.entitlement_of((select auth.uid())) as e;
  if not found then
    return;
  end if;
  charged := private.assistant_tokens_today((select auth.uid()));
  return query
  select s.shown, charged, s.shown - least(charged, s.shown)
  from private.assistant_token_budgets as b
  cross join lateral (
    select case when b.plan = 'special' then null else b.daily_tokens end as shown) as s
  where b.plan = entitled;
end;
$$;

-- Gives [user_id] a gift: [amount] days of Plus, after any Plus gift it already has, or [amount]
-- photos until this month's end, or the next one's when [next_month] is asked from the 25th on.
-- 'given'; 'reauth' without a sign-in within the last 10 minutes; 'no_user'; 'bad_gift' for a kind,
-- an amount, a reason or a missing request number; 'not_eligible' for an admin or a user on 스페셜
-- or 프로;
-- 'paid' for Plus days on a user paying for Plus and 'has_plan' on one an admin gave it. A
-- [request_id] already given with is answered 'given' again and gives nothing, or 'request_reused'
-- when the rest of the request differs.
create function public.admin_give_gift(
  user_id uuid, kind text, amount integer, reason text, request_id uuid,
  next_month boolean default false
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  why text := btrim(coalesce(admin_give_gift.reason, ''));
  email text;
  held record;
  version bigint;
  starts timestamptz := now();
  ends timestamptz;
  given bigint;
  earlier private.gifts;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  select u.email into email from auth.users as u
    where u.id = admin_give_gift.user_id and not u.is_anonymous;
  if not found then
    return 'no_user';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(admin_give_gift.user_id::text, 1));
  select g.* into earlier from private.gifts as g where g.request_id = admin_give_gift.request_id;
  if found then
    if earlier.user_id = admin_give_gift.user_id
      and earlier.kind is not distinct from admin_give_gift.kind
      and earlier.amount is not distinct from admin_give_gift.amount
      and earlier.reason = why
      and coalesce(admin_give_gift.next_month, false) = (earlier.kind = 'photos'
        and earlier.ends_at > (date_trunc('month', earlier.created_at at time zone 'Asia/Seoul')
          + interval '1 month') at time zone 'Asia/Seoul')
    then
      return 'given';
    end if;
    return 'request_reused';
  end if;
  if admin_give_gift.request_id is null or admin_give_gift.kind is null or admin_give_gift.kind not in ('plus', 'photos')
    or admin_give_gift.amount is null or admin_give_gift.amount < 1
    or admin_give_gift.amount > (case admin_give_gift.kind when 'plus' then 31 else 200 end)
    or char_length(why) not between 1 and 500
    or (coalesce(admin_give_gift.next_month, false)
      and (admin_give_gift.kind <> 'photos'
        or extract(day from now() at time zone 'Asia/Seoul') < 25))
  then
    return 'bad_gift';
  end if;
  select g.* into held from private.live_grant(admin_give_gift.user_id) as g;
  if exists (select from private.admins as a where a.user_id = admin_give_gift.user_id)
    or held.plan in ('max', 'special')
  then
    return 'not_eligible';
  end if;
  if admin_give_gift.kind = 'plus' then
    if held.source = 'store' then
      return 'paid';
    end if;
    if held.source = 'admin' then
      return 'has_plan';
    end if;
    version := (private.plan_version_at('pro', now())).id;
    select greatest(now(), max(g.ends_at)) into starts from private.gifts as g
      where g.user_id = admin_give_gift.user_id and g.kind = 'plus' and g.revoked_at is null;
    ends := private.gift_end(starts, admin_give_gift.amount);
  else
    ends := (date_trunc('month', now() at time zone 'Asia/Seoul')
      + case when admin_give_gift.next_month then interval '2 months' else interval '1 month' end)
      at time zone 'Asia/Seoul';
  end if;
  insert into private.gifts
    (user_id, kind, amount, starts_at, ends_at, version_id, reason, request_id, given_by)
    values (admin_give_gift.user_id, admin_give_gift.kind, admin_give_gift.amount, starts, ends,
      version, why, admin_give_gift.request_id, caller)
    returning id into given;
  perform private.audit('give_gift', 'user', admin_give_gift.user_id::text,
    jsonb_build_object('email', email, 'gift_id', given, 'kind', admin_give_gift.kind,
      'amount', admin_give_gift.amount, 'ends_at', ends, 'reason', why));
  return 'given';
end;
$$;

-- Takes a live gift back: 'revoked'; 'reauth' as above; 'none' for no gift, an ended one or one
-- already taken back. Plus days waiting behind a gift taken back move up to now.
create function public.admin_revoke_gift(gift_id bigint) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  taken private.gifts;
  later private.gifts;
  free_from timestamptz := now();
  moved timestamptz;
begin
  perform private.require_admin();
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  select g.* into taken from private.gifts as g where g.id = admin_revoke_gift.gift_id;
  if not found then
    return 'none';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(taken.user_id::text, 1));
  update private.gifts as g set revoked_at = now()
    where g.id = taken.id and g.revoked_at is null and g.ends_at > now();
  if not found then
    return 'none';
  end if;
  if taken.kind = 'plus' then
    for later in
      select g.* from private.gifts as g
      where g.user_id = taken.user_id and g.kind = 'plus' and g.revoked_at is null
        and g.ends_at > now()
      order by g.starts_at, g.id
    loop
      moved := least(later.starts_at, free_from);
      if moved < later.starts_at then
        update private.gifts as g
          set starts_at = moved, ends_at = private.gift_end(moved, later.amount)
          where g.id = later.id;
        free_from := private.gift_end(moved, later.amount);
      else
        free_from := later.ends_at;
      end if;
    end loop;
  end if;
  perform private.audit('revoke_gift', 'user', taken.user_id::text,
    jsonb_build_object(
      'email', coalesce((select u.email from auth.users as u where u.id = taken.user_id), ''),
      'gift_id', taken.id, 'kind', taken.kind, 'amount', taken.amount));
  return 'revoked';
end;
$$;

-- [user_id]'s gifts, the newest first, with the photos drawn from each photo gift.
create function public.admin_user_gifts(user_id uuid)
returns table (
  id bigint, kind text, amount integer, used integer, starts_at timestamptz, ends_at timestamptz,
  reason text, given_by_email text, created_at timestamptz, revoked_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select g.id, g.kind, g.amount,
    case when g.kind = 'photos' then (select count(*)::integer
      from private.photo_uses(g.user_id, coalesce(
          (select e.plan from private.entitlement_of(g.user_id) as e), 'free'),
        date_trunc('month', g.starts_at, 'Asia/Seoul')) as x
      where x.photo_gift_id = g.id) end,
    g.starts_at, g.ends_at, g.reason, u.email::text, g.created_at, g.revoked_at
  from private.gifts as g
  left join auth.users as u on u.id = g.given_by
  where g.user_id = admin_user_gifts.user_id
  order by g.created_at desc, g.id desc;
end;
$$;

-- The caller's gifts that are not over: what was given and until when, and whether the notice of it
-- was seen. Never why or by whom.
create function public.my_gifts()
returns table (kind text, amount integer, ends_at timestamptz, seen boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select g.kind, g.amount, g.ends_at, g.seen_at is not null
  from private.gifts as g
  where g.user_id = (select auth.uid()) and g.revoked_at is null and g.ends_at > now()
  order by g.created_at, g.id;
$$;

create function public.mark_my_gifts_seen() returns void
language sql
security definer
set search_path = ''
as $$
  update private.gifts as g set seen_at = now()
  where g.user_id = (select auth.uid()) and g.seen_at is null and g.revoked_at is null;
$$;

revoke all on function
  public.admin_give_gift(uuid, text, integer, text, uuid, boolean),
  public.admin_revoke_gift(bigint),
  public.admin_user_gifts(uuid),
  public.my_gifts(),
  public.mark_my_gifts_seen()
  from public, anon;
grant execute on function
  public.admin_give_gift(uuid, text, integer, text, uuid, boolean),
  public.admin_revoke_gift(bigint),
  public.admin_user_gifts(uuid),
  public.my_gifts(),
  public.mark_my_gifts_seen()
  to authenticated;

-- The revert in the header.
create function private.revert_gifts() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  update private.gifts set revoked_at = now() where revoked_at is null and ends_at > now();
  delete from private.safety_caps;
  update private.assistant_token_budgets set daily_tokens = null
    where plan = 'special' and daily_tokens = 3000000;
  revoke execute on function public.admin_give_gift(uuid, text, integer, text, uuid, boolean)
    from authenticated;
end;
$revert$;

revoke all on function private.revert_gifts() from public, anon, authenticated;
