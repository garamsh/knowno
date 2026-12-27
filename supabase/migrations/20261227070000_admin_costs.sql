-- The admin area's estimate of the assistant's cost (ADR 0296): new `private.model_prices` with
-- `admin_set_model_price`, `admin_assistant_cost` and `admin_triage_cost`.
--
-- Changes no row and no existing object.
--
-- Revert, run once against production and before the reverts of the assistant's and report
-- triage's migrations, whose tables these functions read: `select private.revert_admin_costs();`,
-- then `drop function private.revert_admin_costs();`. It drops the functions and
-- `private.model_prices`, which holds the prices the admins entered.

-- A model's price in US dollars, appended and never rewritten: per million input and output
-- tokens, per million input tokens read from the prompt cache, and per thousand web searches. A
-- call is costed at the price in effect when it was made, and at a model's first price when it was
-- made before any.
create table private.model_prices (
  id bigint generated always as identity primary key,
  provider text not null check (provider in ('openrouter', 'openai', 'anthropic')),
  model text not null check (private.model_fits(provider, model)),
  input_usd numeric not null check (input_usd between 0 and 10000),
  output_usd numeric not null check (output_usd between 0 and 10000),
  search_usd numeric not null check (search_usd between 0 and 10000),
  cache_read_usd numeric not null check (cache_read_usd between 0 and 10000),
  starts_at timestamptz not null default clock_timestamp(),
  set_by uuid references auth.users on delete set null
);

create index model_prices_model on private.model_prices (provider, model, starts_at);
create index model_prices_set_by on private.model_prices (set_by);

alter table private.model_prices enable row level security;
revoke all on private.model_prices from public, anon, authenticated, service_role;

-- Sets [provider]'s [model] price from now and records it: 'saved'; 'reauth' without a sign-in
-- within the last 10 minutes, 'bad_model', 'bad_price' for a price missing or outside 0 to 10000,
-- and 'unchanged' when it is already the price, each recording nothing.
create function public.admin_set_model_price(
  provider text, model text, input_usd numeric, output_usd numeric, search_usd numeric,
  cache_read_usd numeric
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  previous private.model_prices;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  if admin_set_model_price.provider is null or admin_set_model_price.model is null
    or not coalesce(private.model_fits(admin_set_model_price.provider,
      admin_set_model_price.model), false)
  then
    return 'bad_model';
  end if;
  if num_nulls(admin_set_model_price.input_usd, admin_set_model_price.output_usd,
      admin_set_model_price.search_usd, admin_set_model_price.cache_read_usd) > 0
    or least(admin_set_model_price.input_usd, admin_set_model_price.output_usd,
      admin_set_model_price.search_usd, admin_set_model_price.cache_read_usd) < 0
    or greatest(admin_set_model_price.input_usd, admin_set_model_price.output_usd,
      admin_set_model_price.search_usd, admin_set_model_price.cache_read_usd) > 10000
  then
    return 'bad_price';
  end if;
  select p.* into previous from private.model_prices as p
    where p.provider = admin_set_model_price.provider and p.model = admin_set_model_price.model
    order by p.starts_at desc, p.id desc limit 1;
  if previous.input_usd = admin_set_model_price.input_usd
    and previous.output_usd = admin_set_model_price.output_usd
    and previous.search_usd = admin_set_model_price.search_usd
    and previous.cache_read_usd = admin_set_model_price.cache_read_usd
  then
    return 'unchanged';
  end if;
  insert into private.model_prices
    (provider, model, input_usd, output_usd, search_usd, cache_read_usd, set_by)
    values (admin_set_model_price.provider, admin_set_model_price.model,
      admin_set_model_price.input_usd, admin_set_model_price.output_usd,
      admin_set_model_price.search_usd, admin_set_model_price.cache_read_usd, caller);
  perform private.audit('set_model_price', 'model_price',
    admin_set_model_price.provider || ':' || admin_set_model_price.model,
    jsonb_build_object('input_usd', admin_set_model_price.input_usd,
      'output_usd', admin_set_model_price.output_usd,
      'search_usd', admin_set_model_price.search_usd,
      'cache_read_usd', admin_set_model_price.cache_read_usd));
  return 'saved';
end;
$$;

-- Where a cost figure starts: the last [days] UTC days (1 to 90), today included, or, for null,
-- this UTC calendar month, which the providers bill by.
create function private.cost_since(days integer) returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select case when cost_since.days is null then date_trunc('month', now(), 'UTC')
    else date_trunc('day', now(), 'UTC')
      - make_interval(days => least(greatest(cost_since.days, 1), 90) - 1)
  end;
$$;

revoke all on function private.cost_since(integer) from public, anon, authenticated, service_role;

-- The assistant's model calls since `private.cost_since(days)`, one row per provider and model,
-- a photo read under the configuration's reading model where it names one, with the models the
-- plans answer and read photos with now even without a call: the calls, their tokens (input
-- includes what was read from the cache, output includes reasoning) and web searches, their cost at `private.model_prices`, null for a model
-- without a price, and the price now with the time it was set.
create function public.admin_assistant_cost(days integer default null)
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
      m.cache_read_tokens as cache_read, false as reading
    from private.assistant_messages as m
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
$$;

-- What report triage spent since `private.cost_since(days)`, as its ledger records it.
create function public.admin_triage_cost(days integer default null) returns numeric
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return (select coalesce(sum(x.cost_usd), 0) from private.triage_spend as x
    where x.created_at >= private.cost_since(admin_triage_cost.days));
end;
$$;

revoke all on function public.admin_set_model_price(text, text, numeric, numeric, numeric, numeric),
  public.admin_assistant_cost(integer), public.admin_triage_cost(integer)
  from public, anon;
grant execute on function public.admin_set_model_price(text, text, numeric, numeric, numeric, numeric),
  public.admin_assistant_cost(integer), public.admin_triage_cost(integer)
  to authenticated;

-- The revert in the header.
create function private.revert_admin_costs() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  drop function public.admin_set_model_price(text, text, numeric, numeric, numeric, numeric);
  drop function public.admin_assistant_cost(integer);
  drop function public.admin_triage_cost(integer);
  drop function private.cost_since(integer);
  drop table private.model_prices;
end;
$revert$;

revoke all on function private.revert_admin_costs() from public, anon, authenticated, service_role;
