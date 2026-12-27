-- Reading a photo again (ADR 0315): a user asks for one photo's cards to be made anew by a stronger
-- model. `extract-cards` begins it with `public.begin_reread` and ends it with
-- `public.finish_reread`; it is no photo of the plan's limit, and its cost is part of
-- `private.ai_cost_month`.
--
-- `private.photo_marks` tells whether a photo sent is the one the cards were made of: a value
-- computed from the photo and its user under a key of the function's, never the photo, held against
-- for 24 hours and then deleted. `private.reread_terms` holds each plan's terms, closed for every
-- plan until an admin opens them, and `private.reread_model` the model.
--
-- Changes no row, and adds the price of the model rereading starts with unless it has one. Replaces
-- `private.ai_cost_month` and `public.admin_assistant_cost`, each with the photos read again added.
-- Needs 20261227070000_admin_costs.sql, 20261227090000_refinements.sql and
-- 20261227093000_ai_cost_limits.sql.
--
-- Revert, run once against production before `private.revert_ai_cost_limits()` if that is run too,
-- the function `extract-cards` going back first: `select private.revert_rereads();`, then
-- `drop function private.revert_rereads();`. The price stays.

create table private.photo_marks (
  usage_id bigint primary key references public.extraction_usage on delete cascade,
  mark bytea not null check (octet_length(mark) = 32),
  created_at timestamptz not null default now()
);

create index photo_marks_created_at on private.photo_marks (created_at);

-- Each plan's terms: whether it may read a photo again at all, and how many it may a calendar month
-- and a day in Asia/Seoul, null for no limit. Who set them and when.
create table private.reread_terms (
  plan text primary key check (plan in ('free', 'pro', 'max', 'special')),
  open boolean not null,
  month_limit integer check (month_limit between 0 and 1000),
  day_limit integer check (day_limit between 0 and 1000),
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now()
);

create index reread_terms_set_by on private.reread_terms (set_by);

insert into private.reread_terms (plan, open, month_limit, day_limit) values
  ('free', false, null, null), ('pro', false, 10, null),
  ('max', false, 10, null), ('special', false, null, 30);

-- The model that reads photos again, one row.
create table private.reread_model (
  only_row boolean primary key default true check (only_row),
  provider text not null check (provider in ('openrouter', 'openai', 'anthropic')),
  model text not null check (private.model_fits(provider, model)),
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now()
);

create index reread_model_set_by on private.reread_model (set_by);

insert into private.reread_model (provider, model)
  values ('openrouter', 'anthropic/claude-sonnet-5.6');

-- https://openrouter.ai/api/v1/models, read 2026-12-27.
insert into private.model_prices
  (provider, model, input_usd, output_usd, search_usd, cache_read_usd)
  select 'openrouter', 'anthropic/claude-sonnet-5.6', 2, 10, 10, 0.1
  where not exists (select from private.model_prices as p
    where p.provider = 'openrouter' and p.model = 'anthropic/claude-sonnet-5.6');

-- Every photo read again, what served it and, once it ended, its outcome, cards and tokens, null
-- when the provider reported none.
create table private.rereads (
  id bigint generated always as identity primary key,
  usage_id bigint not null references public.extraction_usage on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  plan text not null,
  provider text not null,
  model text not null,
  prompt_version_id bigint not null references private.prompt_versions,
  created_at timestamptz not null default now(),
  outcome text check (outcome in ('ok', 'no_cards', 'invalid_output', 'model_error')),
  cards_returned integer check (cards_returned >= 0),
  input_tokens integer check (input_tokens >= 0),
  output_tokens integer check (output_tokens >= 0),
  latency_ms integer check (latency_ms >= 0),
  check (num_nulls(outcome, cards_returned, latency_ms) in (0, 3)),
  check (outcome is null or (outcome = 'ok') = (cards_returned > 0))
);

create index rereads_usage_id on private.rereads (usage_id);
create index rereads_user_id_created_at on private.rereads (user_id, created_at);
create index rereads_prompt_version_id on private.rereads (prompt_version_id);

alter table private.photo_marks enable row level security;
alter table private.reread_terms enable row level security;
alter table private.reread_model enable row level security;
alter table private.rereads enable row level security;
revoke all on private.photo_marks, private.reread_terms, private.reread_model, private.rereads
  from public, anon, authenticated, service_role;

-- Keeps [mark], the value `_shared/photo_mark.ts` computes, of the photo of [usage_id], when its
-- user's plan is open for reading again; for any other it keeps nothing.
create function public.mark_photo(usage_id bigint, mark bytea) returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.photo_marks (usage_id, mark)
    select u.id, mark_photo.mark
    from public.extraction_usage as u
    cross join lateral private.entitlement_of(u.user_id) as e
    join private.reread_terms as t on t.plan = e.plan
    where u.id = mark_photo.usage_id and t.open;
$$;

-- Deletes the marks no longer held against.
create function private.purge_photo_marks() returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.photo_marks where created_at <= now() - interval '24 hours';
$$;

select cron.schedule('purge-photo-marks', '15 * * * *', 'select private.purge_photo_marks()');

-- `private.ai_cost_month` as 20261227093000_ai_cost_limits.sql made it, with the photos read again
-- as one more part of `calls`, each at the price of the model that read it.
create or replace function private.ai_cost_month(user_id uuid) returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  with calls as (
    select m.created_at, m.input_tokens, m.output_tokens, m.cache_read_tokens,
      m.web_search_requests as searches,
      case when r.reads_photo then coalesce(c.reading_provider, c.provider)
        else c.provider end as provider,
      case when r.reads_photo then coalesce(c.reading_model, c.model) else c.model end as model
    from private.assistant_messages as m
    join private.assistant_configurations as c on c.id = m.configuration_id
    left join private.refinements as r on r.message_id = m.id
    where m.user_id = ai_cost_month.user_id and m.outcome is not null
      and m.created_at >= date_trunc('month', now(), 'Asia/Seoul')
    union all
    select s.created_at, s.input_tokens, s.output_tokens, s.cache_read_tokens, 0,
      coalesce(c.reading_provider, c.provider), coalesce(c.reading_model, c.model)
    from private.assistant_job_steps as s
    join private.assistant_configurations as c on c.id = s.configuration_id
    where s.user_id = ai_cost_month.user_id and s.outcome is not null
      and s.created_at >= date_trunc('month', now(), 'Asia/Seoul')
    union all
    select r.created_at, coalesce(r.input_tokens, 0), coalesce(r.output_tokens, 0), 0, 0,
      r.provider, r.model
    from private.rereads as r
    where r.user_id = ai_cost_month.user_id and r.outcome is not null
      and r.created_at >= date_trunc('month', now(), 'Asia/Seoul')
  )
  select coalesce(sum((
    (u.input_tokens - least(u.cache_read_tokens, u.input_tokens))
      * coalesce(p.input_usd, x.input_usd)
    + least(u.cache_read_tokens, u.input_tokens) * coalesce(p.cache_read_usd, x.cache_read_usd)
    + u.output_tokens * coalesce(p.output_usd, x.output_usd)
    + u.searches * coalesce(p.search_usd, x.search_usd) * 1000
  ) / 1000000 * x.krw_per_usd), 0)
  from calls as u
  cross join private.ai_cost_settings as x
  left join lateral (
    select y.* from private.model_prices as y
    where y.provider = u.provider and y.model = u.model
    order by y.starts_at <= u.created_at desc,
      abs(extract(epoch from y.starts_at - u.created_at)), y.id desc
    limit 1
  ) as p on true;
$$;

-- `public.admin_assistant_cost` as 20261227093000_ai_cost_limits.sql made it, with the photos read
-- again.
create or replace function public.admin_assistant_cost(days integer default null)
returns table (
  provider text,
  model text,
  calls bigint,
  input_tokens bigint,
  output_tokens bigint,
  web_searches bigint,
  cost_usd numeric,
  input_usd numeric,
  output_usd numeric,
  search_usd numeric,
  priced_at timestamptz,
  cache_read_tokens bigint,
  cache_read_usd numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since timestamptz;
begin
  perform private.require_admin();
  since := private.cost_since(admin_assistant_cost.days);
  return query
  with prices as (
    select p.provider, p.model, p.input_usd, p.output_usd, p.search_usd, p.cache_read_usd,
      p.starts_at,
      case when lag(p.id) over w is null then '-infinity' else p.starts_at end as covers_from,
      coalesce(lead(p.starts_at) over w, 'infinity') as covers_to
    from private.model_prices as p
    window w as (partition by p.provider, p.model order by p.starts_at, p.id)
  ), used as (
    select m.configuration_id, m.created_at, coalesce(m.model_calls, 0) as calls,
      m.input_tokens, m.output_tokens, m.web_search_requests as searches,
      m.cache_read_tokens as cache_read, coalesce(r.reads_photo, false) as reading
    from private.assistant_messages as m
    left join private.refinements as r on r.message_id = m.id
    where m.created_at >= since
    union all
    select s.configuration_id, s.created_at, 1, s.input_tokens, s.output_tokens, 0,
      s.cache_read_tokens, true
    from private.assistant_job_steps as s
    where s.created_at >= since
  ), named as (
    select case when u.reading then coalesce(c.reading_provider, c.provider)
        else c.provider end as provider,
      case when u.reading then coalesce(c.reading_model, c.model) else c.model end as model,
      u.created_at, u.calls,
      coalesce(u.input_tokens, 0) as input_tokens, coalesce(u.output_tokens, 0) as output_tokens,
      coalesce(u.searches, 0) as searches,
      least(u.cache_read, coalesce(u.input_tokens, 0)) as cache_read
    from used as u
    join private.assistant_configurations as c on c.id = u.configuration_id
    union all
    select r.provider, r.model, r.created_at, 1, coalesce(r.input_tokens, 0),
      coalesce(r.output_tokens, 0), 0, 0
    from private.rereads as r
    where r.created_at >= since
  ), summed as (
    select n.provider, n.model, sum(n.calls) as calls, sum(n.input_tokens) as input_tokens,
      sum(n.output_tokens) as output_tokens, sum(n.searches) as searches,
      sum(n.cache_read) as cache_read,
      sum((n.input_tokens - n.cache_read) * p.input_usd / 1000000
        + n.cache_read * p.cache_read_usd / 1000000
        + n.output_tokens * p.output_usd / 1000000
        + n.searches * p.search_usd / 1000) as cost
    from named as n
    left join prices as p on p.provider = n.provider and p.model = n.model
      and n.created_at >= p.covers_from and n.created_at < p.covers_to
    group by n.provider, n.model
  ), answering as (
    select distinct c.provider, c.model
    from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.label = 'active'
    union
    select c.reading_provider, c.reading_model
    from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where l.label = 'active' and c.reading_model is not null
  ), models as (
    select s.provider, s.model from summed as s
    union
    select a.provider, a.model from answering as a
  )
  select m.provider, m.model, coalesce(s.calls, 0)::bigint, coalesce(s.input_tokens, 0)::bigint,
    coalesce(s.output_tokens, 0)::bigint, coalesce(s.searches, 0)::bigint,
    case when p.starts_at is not null then round(coalesce(s.cost, 0), 6) end,
    p.input_usd, p.output_usd, p.search_usd, p.starts_at, coalesce(s.cache_read, 0)::bigint,
    p.cache_read_usd
  from models as m
  left join summed as s on s.provider = m.provider and s.model = m.model
  left join prices as p on p.provider = m.provider and p.model = m.model
    and p.covers_to = 'infinity'
  order by m.provider, m.model;
end;
$$;

-- What [user_id]'s plan lets it read again, with what it has: the photos read again since the 1st of
-- the month and since the day began in Asia/Seoul, one that made no card counting toward neither;
-- how many more this month, null for no limit; whether its month's cost is spent; and whether the
-- model can be called, which needs its provider's key and a price, since the month's cost would
-- count one without a price as a cheap one. No row for a plan without terms.
create function private.reread_plan(user_id uuid)
returns table (
  plan text, open boolean, month_limit integer, month_used integer, left_month integer,
  day_limit integer, day_used integer, spent boolean, ready boolean, provider text, model text
)
language sql
stable
security definer
set search_path = ''
as $$
  select e.plan, t.open, t.month_limit, r.month,
    -- `greatest` passes over a null, which is no limit.
    case when t.month_limit is not null then greatest(t.month_limit - r.month, 0) end,
    t.day_limit, r.day,
    private.ai_cost_spent(reread_plan.user_id, e.plan),
    exists (select from private.provider_keys as k where k.provider = m.provider)
      and exists (select from private.model_prices as p
        where p.provider = m.provider and p.model = m.model),
    m.provider, m.model
  from private.entitlement_of(reread_plan.user_id) as e
  join private.reread_terms as t on t.plan = e.plan
  cross join private.reread_model as m
  cross join lateral (
    select count(*)::integer as month,
      (count(*) filter (where x.created_at >= date_trunc('day', now(), 'Asia/Seoul')))::integer
        as day
    from private.rereads as x
    where x.user_id = reread_plan.user_id and x.outcome = 'ok'
      and x.created_at >= date_trunc('month', now(), 'Asia/Seoul')
  ) as r;
$$;

-- The photos of [set_ids], 1 to 50, that are live sets of [user_id]'s: whether each may be read
-- again no more, having been so once or begun 3 times, and its mark, null when it has none of the
-- last 24 hours.
create function private.reread_photos(user_id uuid, set_ids uuid[])
returns table (set_id uuid, usage_id bigint, done boolean, closed boolean, mark bytea)
language sql
stable
security definer
set search_path = ''
as $$
  select c.set_id, c.usage_id, r.done, r.done or r.starts >= 3, m.mark
  from private.extraction_calls as c
  cross join lateral (
    select count(*) as starts, coalesce(bool_or(x.outcome = 'ok'), false) as done
    from private.rereads as x where x.usage_id = c.usage_id
  ) as r
  left join private.photo_marks as m
    on m.usage_id = c.usage_id and m.created_at > now() - interval '24 hours'
  where cardinality(reread_photos.set_ids) <= 50 and c.set_id = any(reread_photos.set_ids)
    and private.card_sets_live(reread_photos.user_id, array[c.set_id]);
$$;

-- Begins reading the photo of [set_id] again for [user_id], [mark] being that of the photo sent. The
-- `verdict` is `started`, with the read recorded and what serves it: the reread model and the prompt
-- that makes the user's cards; or why it was refused, with nothing recorded: `not_open`,
-- `set_not_found`, `reread_done`, `reread_expired`, `other_photo`, `reread_limit` with the limit and
-- its period, `month_limit`, `unavailable` or `busy`. No row while the plan has no terms or no
-- prompt. It holds the user's assistant lock, so two requests cannot both take the last one.
create function public.begin_reread(user_id uuid, set_id uuid, mark bytea)
returns table (
  verdict text, plan text, reread_limit integer, period text, reread_id bigint, provider text,
  model text, prompt_version_id bigint, prompt text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  terms record;
  photo record;
  refused text;
  version private.prompt_versions;
  reread bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended(begin_reread.user_id::text, 7));
  select t.* into terms from private.reread_plan(begin_reread.user_id) as t;
  if not found then
    return;
  end if;
  select p.* into photo
    from private.reread_photos(begin_reread.user_id, array[begin_reread.set_id]) as p;
  refused := case
    when not terms.open then 'not_open'
    when photo.usage_id is null then 'set_not_found'
    when photo.closed then 'reread_done'
    when photo.mark is null then 'reread_expired'
    when photo.mark is distinct from begin_reread.mark then 'other_photo'
    when terms.month_used >= terms.month_limit or terms.day_used >= terms.day_limit
      then 'reread_limit'
    when terms.spent then 'month_limit'
    when not terms.ready then 'unavailable'
    -- 150 s is past the 60 s of a read and the 120 s of a message, as `begin_assistant_message`
    -- has it.
    when exists (select from private.rereads as r
        where r.user_id = begin_reread.user_id and r.outcome is null
          and r.created_at > now() - interval '150 seconds')
      or exists (select from private.assistant_messages as m
        where m.user_id = begin_reread.user_id and m.outcome is null
          and m.created_at > now() - interval '150 seconds')
      then 'busy'
  end;
  if refused is not null then
    return query select refused, terms.plan,
      case when refused <> 'reread_limit' then null
        when terms.month_used >= terms.month_limit then terms.month_limit
        else terms.day_limit end,
      case when refused <> 'reread_limit' then null
        when terms.month_used >= terms.month_limit then 'month' else 'day' end,
      null::bigint, null::text, null::text, null::bigint, null::text;
    return;
  end if;
  -- As `begin_extraction` picks the configuration that makes the user's cards.
  select v.* into version
  from private.ai_configuration_labels as l
  join private.ai_configurations as c on c.id = l.configuration_id
  join private.prompt_versions as v on v.id = c.prompt_version_id
  where l.plan = terms.plan and (l.label = 'active' or (l.label = 'test'
    and exists (select from private.admins as a where a.user_id = begin_reread.user_id)))
  order by l.label = 'test' desc
  limit 1;
  if not found then
    return;
  end if;
  insert into private.rereads (usage_id, user_id, plan, provider, model, prompt_version_id)
    values (photo.usage_id, begin_reread.user_id, terms.plan, terms.provider, terms.model,
      version.id)
    returning id into reread;
  return query select 'started'::text, terms.plan, null::integer, null::text, reread,
    terms.provider, terms.model, version.id, version.text;
end;
$$;

-- Records how the read [reread_id] ended, once, and answers how many more its user may have this
-- month, null for no limit.
create function public.finish_reread(
  reread_id bigint, outcome text, cards_returned integer, input_tokens integer,
  output_tokens integer, latency_ms integer
) returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  reader uuid;
begin
  if finish_reread.outcome is null then
    raise exception 'a read ends with an outcome' using errcode = '23502';
  end if;
  update private.rereads as r
    set outcome = finish_reread.outcome, cards_returned = finish_reread.cards_returned,
      input_tokens = finish_reread.input_tokens, output_tokens = finish_reread.output_tokens,
      latency_ms = finish_reread.latency_ms
    where r.id = finish_reread.reread_id and r.outcome is null
    returning r.user_id into reader;
  if not found then
    raise exception 'no read % to finish', finish_reread.reread_id using errcode = 'P0002';
  end if;
  return (select t.left_month from private.reread_plan(reader) as t);
end;
$$;

-- What the caller may read again, naming no plan: whether it is open; how many more this month, null
-- for no limit; and of [set_ids], 1 to 50, those read again already and those that may be now, which
-- `public.begin_reread` refuses only as `other_photo` or `busy`.
create function public.reread_allowance(set_ids uuid[])
returns table (open boolean, left_month integer, done uuid[], available uuid[])
language sql
stable
security definer
set search_path = ''
as $$
  select t.open, t.left_month,
    coalesce(array_agg(p.set_id order by p.set_id) filter (where p.done), '{}'),
    coalesce(array_agg(p.set_id order by p.set_id) filter (where t.open and not p.closed
      and p.mark is not null and t.ready and not t.spent
      and (t.month_limit is null or t.month_used < t.month_limit)
      and (t.day_limit is null or t.day_used < t.day_limit)), '{}')
  from private.reread_plan((select auth.uid())) as t
  left join private.reread_photos((select auth.uid()), reread_allowance.set_ids) as p on true
  where (select auth.uid()) is not null
  group by t.open, t.left_month;
$$;

-- Each plan's terms, with who set them and when.
create function public.admin_reread_terms()
returns table (
  plan text, open boolean, month_limit integer, day_limit integer, set_by_email text,
  set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select t.plan, t.open, t.month_limit, t.day_limit, u.email::text, t.set_at
  from private.reread_terms as t
  left join auth.users as u on u.id = t.set_by
  order by array_position(array['free', 'pro', 'max', 'special'], t.plan);
end;
$$;

-- Sets [plan]'s terms, a null limit for none, and records them with those before: 'set';
-- 'unchanged' for the terms it has, 'bad_plan' for a plan that has none, and 'bad_terms' for a limit
-- outside 0 to 1000 or [open] left null, each recording nothing.
create function public.admin_set_reread_terms(
  plan text, open boolean, month_limit integer, day_limit integer
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.reread_terms;
begin
  select t.* into before from private.reread_terms as t
    where t.plan = admin_set_reread_terms.plan
    for update;
  if not found then
    return 'bad_plan';
  end if;
  if admin_set_reread_terms.open is null
    or admin_set_reread_terms.month_limit not between 0 and 1000
    or admin_set_reread_terms.day_limit not between 0 and 1000
  then
    return 'bad_terms';
  end if;
  if (before.open, before.month_limit, before.day_limit) is not distinct from
    (admin_set_reread_terms.open, admin_set_reread_terms.month_limit,
      admin_set_reread_terms.day_limit)
  then
    return 'unchanged';
  end if;
  update private.reread_terms as t
    set open = admin_set_reread_terms.open, month_limit = admin_set_reread_terms.month_limit,
      day_limit = admin_set_reread_terms.day_limit, set_by = caller, set_at = now()
    where t.plan = before.plan;
  perform private.audit('set_reread_terms', 'plan', before.plan, jsonb_build_object(
    'open', admin_set_reread_terms.open, 'open_before', before.open,
    'month_limit', admin_set_reread_terms.month_limit, 'month_limit_before', before.month_limit,
    'day_limit', admin_set_reread_terms.day_limit, 'day_limit_before', before.day_limit));
  return 'set';
end;
$$;

-- The model that reads photos again, and whether it has a price, with who set it and when.
create function public.admin_reread_model()
returns table (
  provider text, model text, priced boolean, set_by_email text, set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select m.provider, m.model,
    exists (select from private.model_prices as p
      where p.provider = m.provider and p.model = m.model),
    u.email::text, m.set_at
  from private.reread_model as m
  left join auth.users as u on u.id = m.set_by;
end;
$$;

-- Sets the model that reads photos again and records it with the one before: 'set'; 'reauth' without
-- a sign-in within the last 10 minutes, 'bad_model', 'unpriced' for a model without a price, and
-- 'unchanged', each recording nothing.
create function public.admin_set_reread_model(provider text, model text) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.reread_model;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  if not coalesce(private.model_fits(admin_set_reread_model.provider,
    admin_set_reread_model.model), false)
  then
    return 'bad_model';
  end if;
  if not exists (select from private.model_prices as p
    where p.provider = admin_set_reread_model.provider and p.model = admin_set_reread_model.model)
  then
    return 'unpriced';
  end if;
  select m.* into before from private.reread_model as m for update;
  if (before.provider, before.model)
    = (admin_set_reread_model.provider, admin_set_reread_model.model)
  then
    return 'unchanged';
  end if;
  update private.reread_model as m
    set provider = admin_set_reread_model.provider, model = admin_set_reread_model.model,
      set_by = caller, set_at = now();
  perform private.audit('set_reread_model', 'reread_model', 'all', jsonb_build_object(
    'provider', admin_set_reread_model.provider, 'model', admin_set_reread_model.model,
    'provider_before', before.provider, 'model_before', before.model));
  return 'set';
end;
$$;

revoke all on function private.purge_photo_marks(), private.reread_plan(uuid),
  private.reread_photos(uuid, uuid[])
  from public, anon, authenticated, service_role;
revoke all on function public.mark_photo(bigint, bytea), public.begin_reread(uuid, uuid, bytea),
  public.finish_reread(bigint, text, integer, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.mark_photo(bigint, bytea), public.begin_reread(uuid, uuid, bytea),
  public.finish_reread(bigint, text, integer, integer, integer, integer)
  to service_role;
revoke all on function public.reread_allowance(uuid[]), public.admin_reread_terms(),
  public.admin_set_reread_terms(text, boolean, integer, integer), public.admin_reread_model(),
  public.admin_set_reread_model(text, text)
  from public, anon;
grant execute on function public.reread_allowance(uuid[]), public.admin_reread_terms(),
  public.admin_set_reread_terms(text, boolean, integer, integer), public.admin_reread_model(),
  public.admin_set_reread_model(text, text)
  to authenticated;

-- The revert the header names: the two functions as the migration before made them, and what this one
-- made dropped, but the price.
create function private.revert_rereads() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  perform cron.unschedule('purge-photo-marks');
  drop function public.admin_set_reread_model(text, text);
  drop function public.admin_reread_model();
  drop function public.admin_set_reread_terms(text, boolean, integer, integer);
  drop function public.admin_reread_terms();
  drop function public.reread_allowance(uuid[]);
  drop function public.finish_reread(bigint, text, integer, integer, integer, integer);
  drop function public.begin_reread(uuid, uuid, bytea);
  drop function private.reread_photos(uuid, uuid[]);
  drop function private.reread_plan(uuid);
  drop function private.purge_photo_marks();
  drop function public.mark_photo(bigint, bytea);
  execute $sql$
    create or replace function private.ai_cost_month(user_id uuid) returns numeric
    language sql
    stable
    security definer
    set search_path = ''
    as $$
      with calls as (
        select m.created_at, m.input_tokens, m.output_tokens, m.cache_read_tokens,
          m.web_search_requests as searches, m.configuration_id,
          coalesce(r.reads_photo, false) as reading
        from private.assistant_messages as m
        left join private.refinements as r on r.message_id = m.id
        where m.user_id = ai_cost_month.user_id and m.outcome is not null
          and m.created_at >= date_trunc('month', now(), 'Asia/Seoul')
        union all
        select s.created_at, s.input_tokens, s.output_tokens, s.cache_read_tokens, 0,
          s.configuration_id, true
        from private.assistant_job_steps as s
        where s.user_id = ai_cost_month.user_id and s.outcome is not null
          and s.created_at >= date_trunc('month', now(), 'Asia/Seoul')
      )
      select coalesce(sum((
        (u.input_tokens - least(u.cache_read_tokens, u.input_tokens))
          * coalesce(p.input_usd, x.input_usd)
        + least(u.cache_read_tokens, u.input_tokens) * coalesce(p.cache_read_usd, x.cache_read_usd)
        + u.output_tokens * coalesce(p.output_usd, x.output_usd)
        + u.searches * coalesce(p.search_usd, x.search_usd) * 1000
      ) / 1000000 * x.krw_per_usd), 0)
      from calls as u
      join private.assistant_configurations as c on c.id = u.configuration_id
      cross join private.ai_cost_settings as x
      left join lateral (
        select y.* from private.model_prices as y
        where y.provider = case when u.reading then coalesce(c.reading_provider, c.provider)
            else c.provider end
          and y.model = case when u.reading then coalesce(c.reading_model, c.model) else c.model end
        order by y.starts_at <= u.created_at desc,
          abs(extract(epoch from y.starts_at - u.created_at)), y.id desc
        limit 1
      ) as p on true;
    $$
  $sql$;
  execute $sql$
    create or replace function public.admin_assistant_cost(days integer default null)
    returns table (
      provider text,
      model text,
      calls bigint,
      input_tokens bigint,
      output_tokens bigint,
      web_searches bigint,
      cost_usd numeric,
      input_usd numeric,
      output_usd numeric,
      search_usd numeric,
      priced_at timestamptz,
      cache_read_tokens bigint,
      cache_read_usd numeric
    )
    language plpgsql
    stable
    security definer
    set search_path = ''
    as $$
    declare
      since timestamptz;
    begin
      perform private.require_admin();
      since := private.cost_since(admin_assistant_cost.days);
      return query
      with prices as (
        select p.provider, p.model, p.input_usd, p.output_usd, p.search_usd, p.cache_read_usd,
          p.starts_at,
          case when lag(p.id) over w is null then '-infinity' else p.starts_at end as covers_from,
          coalesce(lead(p.starts_at) over w, 'infinity') as covers_to
        from private.model_prices as p
        window w as (partition by p.provider, p.model order by p.starts_at, p.id)
      ), used as (
        select m.configuration_id, m.created_at, coalesce(m.model_calls, 0) as calls,
          m.input_tokens, m.output_tokens, m.web_search_requests as searches,
          m.cache_read_tokens as cache_read, coalesce(r.reads_photo, false) as reading
        from private.assistant_messages as m
        left join private.refinements as r on r.message_id = m.id
        where m.created_at >= since
        union all
        select s.configuration_id, s.created_at, 1, s.input_tokens, s.output_tokens, 0,
          s.cache_read_tokens, true
        from private.assistant_job_steps as s
        where s.created_at >= since
      ), named as (
        select case when u.reading then coalesce(c.reading_provider, c.provider)
            else c.provider end as provider,
          case when u.reading then coalesce(c.reading_model, c.model) else c.model end as model,
          u.created_at, u.calls,
          coalesce(u.input_tokens, 0) as input_tokens, coalesce(u.output_tokens, 0) as output_tokens,
          coalesce(u.searches, 0) as searches,
          least(u.cache_read, coalesce(u.input_tokens, 0)) as cache_read
        from used as u
        join private.assistant_configurations as c on c.id = u.configuration_id
      ), summed as (
        select n.provider, n.model, sum(n.calls) as calls, sum(n.input_tokens) as input_tokens,
          sum(n.output_tokens) as output_tokens, sum(n.searches) as searches,
          sum(n.cache_read) as cache_read,
          sum((n.input_tokens - n.cache_read) * p.input_usd / 1000000
            + n.cache_read * p.cache_read_usd / 1000000
            + n.output_tokens * p.output_usd / 1000000
            + n.searches * p.search_usd / 1000) as cost
        from named as n
        left join prices as p on p.provider = n.provider and p.model = n.model
          and n.created_at >= p.covers_from and n.created_at < p.covers_to
        group by n.provider, n.model
      ), answering as (
        select distinct c.provider, c.model
        from private.assistant_configuration_labels as l
        join private.assistant_configurations as c on c.id = l.configuration_id
        where l.label = 'active'
        union
        select c.reading_provider, c.reading_model
        from private.assistant_configuration_labels as l
        join private.assistant_configurations as c on c.id = l.configuration_id
        where l.label = 'active' and c.reading_model is not null
      ), models as (
        select s.provider, s.model from summed as s
        union
        select a.provider, a.model from answering as a
      )
      select m.provider, m.model, coalesce(s.calls, 0)::bigint, coalesce(s.input_tokens, 0)::bigint,
        coalesce(s.output_tokens, 0)::bigint, coalesce(s.searches, 0)::bigint,
        case when p.starts_at is not null then round(coalesce(s.cost, 0), 6) end,
        p.input_usd, p.output_usd, p.search_usd, p.starts_at, coalesce(s.cache_read, 0)::bigint,
        p.cache_read_usd
      from models as m
      left join summed as s on s.provider = m.provider and s.model = m.model
      left join prices as p on p.provider = m.provider and p.model = m.model
        and p.covers_to = 'infinity'
      order by m.provider, m.model;
    end;
    $$
  $sql$;
  drop table private.rereads;
  drop table private.reread_model;
  drop table private.reread_terms;
  drop table private.photo_marks;
end;
$revert$;

revoke all on function private.revert_rereads() from public, anon, authenticated;
