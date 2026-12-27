-- What one user's use of the AI may cost in a month (ADR 0314): each plan's limit in won, over the
-- chat, the chat's photos, the refining of cards and the web searches, and its web searches a month
-- and a message.
--
-- `private.ai_cost_month` is the one sum, of what the calls recorded since the 1st of the month in
-- Asia/Seoul, and none before this migration ran, used, a failed one too, at `private.model_prices`. A model without a price is charged
-- at `private.ai_cost_settings`, never at nothing, and `public.admin_unpriced_models` names it. The
-- first read of a photo by `extract-cards` is its plan's photo limit's and is no part of the sum.
--
-- Changes no existing row. Replaces `begin_assistant_message`, which answers `month_spent` too, `begin_refinement`, which
-- answers the verdict `month_limit`, `next_assistant_job_step`, and `admin_assistant_cost`, which
-- costs a refinement that read a photo as the reading model's, as the sum does.
--
-- Revert, run once against production before `private.revert_refinements()`, the assistant's
-- reverts and that of the admin's costs if those are run too, the functions of the `assistant` bundle going back first:
-- `select private.revert_ai_cost_limits();`, then `drop function private.revert_ai_cost_limits();`.
-- Run again after that, this migration counts from then on, and what an admin set is as it starts here.

-- Each plan's limits, null for none: the won a month, the web searches a month and those of one
-- message. Who set them and when.
create table private.ai_cost_limits (
  plan text primary key check (plan in ('free', 'pro', 'max', 'special')),
  monthly_krw integer check (monthly_krw between 0 and 10000000),
  monthly_searches integer check (monthly_searches between 0 and 100000),
  message_searches integer check (message_searches between 0 and 10),
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now()
);

create index ai_cost_limits_set_by on private.ai_cost_limits (set_by);

insert into private.ai_cost_limits (plan, monthly_krw, monthly_searches, message_searches) values
  ('free', 200, 0, 1), ('pro', 1900, 20, 1), ('max', null, 20, 1), ('special', null, null, null);

-- What every sum is made with, one row: the won a dollar, when the counting began, and the price of a model that has none in
-- `private.model_prices`, in the units that table has. It starts at twice what the models that serve
-- the plans cost on 2026-12-27.
create table private.ai_cost_settings (
  only_row boolean primary key default true check (only_row),
  krw_per_usd numeric not null check (krw_per_usd between 1 and 100000),
  input_usd numeric not null check (input_usd between 0 and 10000),
  output_usd numeric not null check (output_usd between 0 and 10000),
  search_usd numeric not null check (search_usd between 0 and 10000),
  cache_read_usd numeric not null check (cache_read_usd between 0 and 10000),
  counts_from timestamptz not null default now(),
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now()
);

create index ai_cost_settings_set_by on private.ai_cost_settings (set_by);

insert into private.ai_cost_settings
  (krw_per_usd, input_usd, output_usd, search_usd, cache_read_usd)
  values (1450, 0.20, 1.00, 14, 0.02);

alter table private.ai_cost_limits enable row level security;
alter table private.ai_cost_settings enable row level security;
revoke all on private.ai_cost_limits, private.ai_cost_settings
  from public, anon, authenticated, service_role;

-- Since when the month's calls count: the 1st in Asia/Seoul, or when the counting began if later.
create function private.ai_month_start() returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(date_trunc('month', now(), 'Asia/Seoul'),
    (select x.counts_from from private.ai_cost_settings as x));
$$;

-- The won [user_id]'s calls cost since `private.ai_month_start`: the one sum the limit is held to. Whatever else is to count is one more part of `calls`. A call is priced as
-- `public.admin_assistant_cost` prices it: at the price in effect when it was made, or at the
-- model's first when it was made before any.
create function private.ai_cost_month(user_id uuid) returns numeric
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
      and m.created_at >= private.ai_month_start()
    union all
    select s.created_at, s.input_tokens, s.output_tokens, s.cache_read_tokens, 0,
      s.configuration_id, true
    from private.assistant_job_steps as s
    where s.user_id = ai_cost_month.user_id and s.outcome is not null
      and s.created_at >= private.ai_month_start()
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
$$;

-- Whether [user_id] has spent the month of [plan]. Without the settings no call has a price, so a
-- plan with a limit counts as spent.
create function private.ai_cost_spent(user_id uuid, plan text) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select from private.ai_cost_limits as l
    where l.plan = ai_cost_spent.plan
      and l.monthly_krw is not null
      and (not exists (select from private.ai_cost_settings)
        or private.ai_cost_month(ai_cost_spent.user_id) >= l.monthly_krw));
$$;

-- The web searches of [user_id]'s messages since `private.ai_month_start`.
create function private.web_searches_month(user_id uuid) returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(m.web_search_requests), 0)::integer
  from private.assistant_messages as m
  where m.user_id = web_searches_month.user_id
    and m.created_at >= private.ai_month_start();
$$;

revoke all on function private.ai_month_start(), private.ai_cost_month(uuid), private.ai_cost_spent(uuid, text),
  private.web_searches_month(uuid)
  from public, anon, authenticated, service_role;

drop function public.begin_assistant_message(uuid);

-- `begin_assistant_message` as `20261105090000_assistant_tokens.sql` made it, which also lets
-- through no message of a user whose month is spent, `month_spent`, and answers web search and the
-- searches as the plan's limits leave them.
create function public.begin_assistant_message(user_id uuid)
returns table (
  plan text, configuration_id bigint, provider text, model text, prompt_version_id bigint,
  prompt text, web_search boolean, max_searches integer, reasoning_effort text,
  available boolean, token_budget bigint, tokens_used bigint, busy boolean, allowed boolean,
  message_id bigint, month_spent boolean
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
  limits private.ai_cost_limits;
  spent boolean;
  searches integer;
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
  select l.* into limits from private.ai_cost_limits as l where l.plan = entitled;
  spent := private.ai_cost_spent(begin_assistant_message.user_id, entitled);
  searches := least(config.max_searches, limits.message_searches,
    limits.monthly_searches - private.web_searches_month(begin_assistant_message.user_id));
  permitted := usable and not spent and (budget is null or charged < budget) and not running;
  if entitled = 'special' and charged >= budget then
    perform private.note_safety_cap(begin_assistant_message.user_id, 'assistant_tokens', budget);
  end if;
  if permitted then
    insert into private.assistant_messages (user_id, plan, configuration_id)
      values (begin_assistant_message.user_id, entitled, config.id)
      returning id into message;
  end if;
  return query select entitled, config.id, config.provider, config.model,
    config.prompt_version_id, instructions, config.web_search and searches > 0,
    case when searches > 0 then searches else config.max_searches end,
    config.reasoning_effort, usable,
    -- 스페셜 is shown no budget until it has reached the cap.
    case when entitled = 'special' and charged < budget then null else budget end,
    charged, running, permitted, message, spent;
end;
$$;

revoke all on function public.begin_assistant_message(uuid) from public, anon, authenticated;
grant execute on function public.begin_assistant_message(uuid) to service_role;

-- `begin_refinement` as `20261227090000_refinements.sql` made it, with the verdict `month_limit`.
create or replace function public.begin_refinement(user_id uuid, set_ids uuid[], reads_photo boolean)
returns table (
  verdict text, plan text, set_limit integer, used integer, message_id bigint,
  configuration_id bigint, provider text, model text, reasoning_effort text,
  token_budget bigint, tokens_used bigint
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entitled text;
  terms private.refinement_terms;
  counted integer;
  refused text;
  message record;
  config private.assistant_configurations;
begin
  perform pg_advisory_xact_lock(hashtextextended(begin_refinement.user_id::text, 7));
  select e.plan into entitled from private.entitlement_of(begin_refinement.user_id) as e;
  if not found then
    return;
  end if;
  select t.* into terms from private.refinement_terms as t where t.plan = entitled;
  if not found then
    return;
  end if;
  if begin_refinement.set_ids is not null then
    counted := private.refinements_used(begin_refinement.user_id, begin_refinement.set_ids);
  end if;
  refused := case
    when not terms.open then 'not_open'
    when begin_refinement.set_ids is null then case when not terms.notes then 'plan_required' end
    when not private.card_sets_live(begin_refinement.user_id, begin_refinement.set_ids)
      then 'set_not_found'
    when counted >= terms.set_limit then 'refine_limit'
  end;
  if refused is not null then
    return query select refused, entitled, terms.set_limit, counted, null::bigint, null::bigint,
      null::text, null::text, null::text, null::bigint, null::bigint;
    return;
  end if;
  select b.* into message from public.begin_assistant_message(begin_refinement.user_id) as b;
  if not found then
    return;
  end if;
  if message.allowed then
    insert into private.refinements (message_id, set_ids, reads_photo)
      values (message.message_id, begin_refinement.set_ids, begin_refinement.reads_photo);
  end if;
  select c.* into config from private.assistant_configurations as c
    where c.id = message.configuration_id;
  return query select
    case when message.allowed then 'started'
      when not message.available then 'unavailable'
      when message.month_spent then 'month_limit'
      when message.tokens_used >= message.token_budget then 'rate_limited'
      else 'busy' end,
    entitled, terms.set_limit, counted, message.message_id, config.id,
    case when begin_refinement.reads_photo then coalesce(config.reading_provider, config.provider)
      else config.provider end,
    case when begin_refinement.reads_photo then coalesce(config.reading_model, config.model)
      else config.model end,
    case when begin_refinement.reads_photo then coalesce(config.reading_effort, config.reasoning_effort)
      else config.reasoning_effort end,
    message.token_budget, message.tokens_used;
end;
$$;

-- `next_assistant_job_step` as `20261227061000_assistant_reading_model.sql` made it, which also
-- skips the photos of a user whose month is spent.
create or replace function public.next_assistant_job_step()
returns table (
  outcome text, pending bigint, step_id bigint, job_id uuid, user_id uuid, photo_id uuid,
  photo_position integer, attempt integer, plan text, configuration_id bigint, provider text,
  model text, reasoning_effort text, instructions text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  message record;
  job private.assistant_jobs;
  photo private.assistant_job_photos;
  config private.assistant_configurations;
  budget bigint;
  step bigint;
begin
  loop
    select r.msg_id, r.message as body into message
      from pgmq.read('assistant_photo_reads', 150, 1) as r;
    if not found then
      return query select 'empty'::text,
        (select m.queue_length from pgmq.metrics('assistant_photo_reads') as m),
        null::bigint, null::uuid, null::uuid, null::uuid, null::integer, null::integer,
        null::text, null::bigint, null::text, null::text, null::text, null::text;
      return;
    end if;
    select j.* into job from private.assistant_jobs as j
      where j.id = (message.body ->> 'job_id')::uuid;
    if not found then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if not pg_try_advisory_xact_lock(hashtextextended(job.user_id::text, 7)) then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select p.* into photo from private.assistant_job_photos as p
      where p.job_id = job.id and p.position = (message.body ->> 'position')::integer;
    if not found or photo.status <> 'queued' or photo.message_id <> message.msg_id
        or job.status <> 'running' then
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      continue;
    end if;
    if (select count(*) from private.assistant_job_steps as s
        where s.user_id = job.user_id and s.outcome is null
          and s.created_at > now() - interval '150 seconds') >= 3 then
      perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
      continue;
    end if;
    select b.daily_tokens into budget from private.assistant_token_budgets as b
      where b.plan = job.plan;
    if photo.attempts >= 3
        or (budget is not null and private.assistant_tokens_today(job.user_id) >= budget)
        or private.ai_cost_spent(job.user_id, job.plan) then
      update private.assistant_job_photos as p
        set status = case when photo.attempts >= 3 then 'failed' else 'skipped' end,
          message_id = null
        where p.job_id = job.id and p.position = photo.position;
      perform pgmq.delete('assistant_photo_reads', message.msg_id);
      perform private.end_assistant_job_if_read(job.id);
      continue;
    end if;
    update private.assistant_job_photos as p set attempts = p.attempts + 1
      where p.job_id = job.id and p.position = photo.position;
    insert into private.assistant_job_steps (user_id, job_id, position, plan, configuration_id)
      values (job.user_id, job.id, photo.position, job.plan, job.configuration_id)
      returning assistant_job_steps.id into step;
    select c.* into config from private.assistant_configurations as c
      where c.id = job.configuration_id;
    return query select 'step'::text, null::bigint, step, job.id, job.user_id, photo.photo_id,
      photo.position, photo.attempts + 1, job.plan, config.id,
      coalesce(config.reading_provider, config.provider),
      coalesce(config.reading_model, config.model),
      coalesce(config.reading_effort, config.reasoning_effort), job.instructions;
    return;
  end loop;
end;
$$;

-- Each plan's limits, with who set them and when.
create function public.admin_ai_cost_limits()
returns table (
  plan text, monthly_krw integer, monthly_searches integer, message_searches integer,
  set_by_email text, set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select l.plan, l.monthly_krw, l.monthly_searches, l.message_searches, u.email::text, l.set_at
  from private.ai_cost_limits as l
  left join auth.users as u on u.id = l.set_by
  order by array_position(array['free', 'pro', 'max', 'special'], l.plan);
end;
$$;

-- Sets [plan]'s limits, null for none, and records them with those before: 'set'; 'reauth' without
-- a sign-in within the last 10 minutes, 'unchanged' for the limits it has, 'bad_plan' for a plan that has none, and 'bad_limits' outside 0 to 10,000,000
-- won, 0 to 100,000 searches a month or 0 to 10 a message, each recording nothing.
create function public.admin_set_ai_cost_limits(
  plan text, monthly_krw integer, monthly_searches integer, message_searches integer
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.ai_cost_limits;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  select l.* into before from private.ai_cost_limits as l
    where l.plan = admin_set_ai_cost_limits.plan
    for update;
  if not found then
    return 'bad_plan';
  end if;
  if admin_set_ai_cost_limits.monthly_krw not between 0 and 10000000
    or admin_set_ai_cost_limits.monthly_searches not between 0 and 100000
    or admin_set_ai_cost_limits.message_searches not between 0 and 10
  then
    return 'bad_limits';
  end if;
  if (before.monthly_krw, before.monthly_searches, before.message_searches) is not distinct from
    (admin_set_ai_cost_limits.monthly_krw, admin_set_ai_cost_limits.monthly_searches,
      admin_set_ai_cost_limits.message_searches)
  then
    return 'unchanged';
  end if;
  update private.ai_cost_limits as l
    set monthly_krw = admin_set_ai_cost_limits.monthly_krw,
      monthly_searches = admin_set_ai_cost_limits.monthly_searches,
      message_searches = admin_set_ai_cost_limits.message_searches,
      set_by = caller, set_at = now()
    where l.plan = before.plan;
  perform private.audit('set_ai_cost_limits', 'plan', before.plan, jsonb_build_object(
    'monthly_krw', admin_set_ai_cost_limits.monthly_krw,
    'monthly_searches', admin_set_ai_cost_limits.monthly_searches,
    'message_searches', admin_set_ai_cost_limits.message_searches,
    'monthly_krw_before', before.monthly_krw,
    'monthly_searches_before', before.monthly_searches,
    'message_searches_before', before.message_searches));
  return 'set';
end;
$$;

-- The won a dollar and the price of a model that has none, with who set them and when.
create function public.admin_ai_cost_settings()
returns table (
  krw_per_usd numeric, input_usd numeric, output_usd numeric, search_usd numeric,
  cache_read_usd numeric, counts_from timestamptz, set_by_email text, set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select x.krw_per_usd, x.input_usd, x.output_usd, x.search_usd, x.cache_read_usd,
    x.counts_from, u.email::text, x.set_at
  from private.ai_cost_settings as x
  left join auth.users as u on u.id = x.set_by;
end;
$$;

-- Sets them and records them with those before: 'set'; 'reauth' without a sign-in within the last
-- 10 minutes, 'unchanged' for those it has, and
-- 'bad_settings' for one missing, a rate outside 1 to 100,000 or a price outside 0 to 10,000, each
-- recording nothing.
create function public.admin_set_ai_cost_settings(
  krw_per_usd numeric, input_usd numeric, output_usd numeric, search_usd numeric,
  cache_read_usd numeric
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.ai_cost_settings;
  prices numeric[] := array[admin_set_ai_cost_settings.input_usd,
    admin_set_ai_cost_settings.output_usd, admin_set_ai_cost_settings.search_usd,
    admin_set_ai_cost_settings.cache_read_usd];
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  if admin_set_ai_cost_settings.krw_per_usd is null
    or admin_set_ai_cost_settings.krw_per_usd not between 1 and 100000
    or exists (select from unnest(prices) as p where p is null or p not between 0 and 10000)
  then
    return 'bad_settings';
  end if;
  select x.* into before from private.ai_cost_settings as x for update;
  if (before.krw_per_usd, before.input_usd, before.output_usd, before.search_usd,
      before.cache_read_usd)
    = (admin_set_ai_cost_settings.krw_per_usd, prices[1], prices[2], prices[3], prices[4])
  then
    return 'unchanged';
  end if;
  update private.ai_cost_settings as x
    set krw_per_usd = admin_set_ai_cost_settings.krw_per_usd, input_usd = prices[1],
      output_usd = prices[2], search_usd = prices[3], cache_read_usd = prices[4],
      set_by = caller, set_at = now();
  perform private.audit('set_ai_cost_settings', 'ai_cost_settings', 'all', jsonb_build_object(
    'krw_per_usd', admin_set_ai_cost_settings.krw_per_usd, 'input_usd', prices[1],
    'output_usd', prices[2], 'search_usd', prices[3], 'cache_read_usd', prices[4],
    'krw_per_usd_before', before.krw_per_usd, 'input_usd_before', before.input_usd,
    'output_usd_before', before.output_usd, 'search_usd_before', before.search_usd,
    'cache_read_usd_before', before.cache_read_usd));
  return 'set';
end;
$$;

-- The models of the plans' assistant configurations, served or a draft, reading models among them,
-- that have no price and so are charged at `private.ai_cost_settings`.
create function public.admin_unpriced_models()
returns table (provider text, model text, plans text[])
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select n.provider, n.model,
    array_agg(distinct n.plan order by n.plan)
  from (
    select l.plan, c.provider, c.model
    from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    union all
    select l.plan, c.reading_provider, c.reading_model
    from private.assistant_configuration_labels as l
    join private.assistant_configurations as c on c.id = l.configuration_id
    where c.reading_model is not null
  ) as n
  where not exists (select from private.model_prices as p
    where p.provider = n.provider and p.model = n.model)
  group by n.provider, n.model
  order by n.provider, n.model;
end;
$$;

revoke all on function public.admin_ai_cost_limits(),
  public.admin_set_ai_cost_limits(text, integer, integer, integer),
  public.admin_ai_cost_settings(),
  public.admin_set_ai_cost_settings(numeric, numeric, numeric, numeric, numeric),
  public.admin_unpriced_models()
  from public, anon;
grant execute on function public.admin_ai_cost_limits(),
  public.admin_set_ai_cost_limits(text, integer, integer, integer),
  public.admin_ai_cost_settings(),
  public.admin_set_ai_cost_settings(numeric, numeric, numeric, numeric, numeric),
  public.admin_unpriced_models()
  to authenticated;

-- `admin_assistant_cost` as `20261227070000_admin_costs.sql` made it, with a refinement that read a
-- photo under the configuration's reading model, as `private.ai_cost_month` prices it.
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
$$;

-- The revert in the header: the four functions as the migrations before made them.
create function private.revert_ai_cost_limits() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  drop function public.admin_unpriced_models();
  drop function public.admin_set_ai_cost_settings(numeric, numeric, numeric, numeric, numeric);
  drop function public.admin_ai_cost_settings();
  drop function public.admin_set_ai_cost_limits(text, integer, integer, integer);
  drop function public.admin_ai_cost_limits();
  drop function public.begin_assistant_message(uuid);
  execute $sql$
    create function public.begin_assistant_message(user_id uuid)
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
    $$
  $sql$;
  revoke all on function public.begin_assistant_message(uuid) from public, anon, authenticated;
  grant execute on function public.begin_assistant_message(uuid) to service_role;
  execute $sql$
    create or replace function public.begin_refinement(user_id uuid, set_ids uuid[], reads_photo boolean)
    returns table (
      verdict text, plan text, set_limit integer, used integer, message_id bigint,
      configuration_id bigint, provider text, model text, reasoning_effort text,
      token_budget bigint, tokens_used bigint
    )
    language plpgsql
    security definer
    set search_path = ''
    as $$
    declare
      entitled text;
      terms private.refinement_terms;
      counted integer;
      refused text;
      message record;
      config private.assistant_configurations;
    begin
      perform pg_advisory_xact_lock(hashtextextended(begin_refinement.user_id::text, 7));
      select e.plan into entitled from private.entitlement_of(begin_refinement.user_id) as e;
      if not found then
        return;
      end if;
      select t.* into terms from private.refinement_terms as t where t.plan = entitled;
      if not found then
        return;
      end if;
      if begin_refinement.set_ids is not null then
        counted := private.refinements_used(begin_refinement.user_id, begin_refinement.set_ids);
      end if;
      refused := case
        when not terms.open then 'not_open'
        when begin_refinement.set_ids is null then case when not terms.notes then 'plan_required' end
        when not private.card_sets_live(begin_refinement.user_id, begin_refinement.set_ids)
          then 'set_not_found'
        when counted >= terms.set_limit then 'refine_limit'
      end;
      if refused is not null then
        return query select refused, entitled, terms.set_limit, counted, null::bigint, null::bigint,
          null::text, null::text, null::text, null::bigint, null::bigint;
        return;
      end if;
      select b.* into message from public.begin_assistant_message(begin_refinement.user_id) as b;
      if not found then
        return;
      end if;
      if message.allowed then
        insert into private.refinements (message_id, set_ids, reads_photo)
          values (message.message_id, begin_refinement.set_ids, begin_refinement.reads_photo);
      end if;
      select c.* into config from private.assistant_configurations as c
        where c.id = message.configuration_id;
      return query select
        case when message.allowed then 'started'
          when not message.available then 'unavailable'
          when message.tokens_used >= message.token_budget then 'rate_limited'
          else 'busy' end,
        entitled, terms.set_limit, counted, message.message_id, config.id,
        case when begin_refinement.reads_photo then coalesce(config.reading_provider, config.provider)
          else config.provider end,
        case when begin_refinement.reads_photo then coalesce(config.reading_model, config.model)
          else config.model end,
        case when begin_refinement.reads_photo then coalesce(config.reading_effort, config.reasoning_effort)
          else config.reasoning_effort end,
        message.token_budget, message.tokens_used;
    end;
    $$
  $sql$;
  execute $sql$
    create or replace function public.next_assistant_job_step()
    returns table (
      outcome text, pending bigint, step_id bigint, job_id uuid, user_id uuid, photo_id uuid,
      photo_position integer, attempt integer, plan text, configuration_id bigint, provider text,
      model text, reasoning_effort text, instructions text
    )
    language plpgsql
    security definer
    set search_path = ''
    as $$
    declare
      message record;
      job private.assistant_jobs;
      photo private.assistant_job_photos;
      config private.assistant_configurations;
      budget bigint;
      step bigint;
    begin
      loop
        select r.msg_id, r.message as body into message
          from pgmq.read('assistant_photo_reads', 150, 1) as r;
        if not found then
          return query select 'empty'::text,
            (select m.queue_length from pgmq.metrics('assistant_photo_reads') as m),
            null::bigint, null::uuid, null::uuid, null::uuid, null::integer, null::integer,
            null::text, null::bigint, null::text, null::text, null::text, null::text;
          return;
        end if;
        select j.* into job from private.assistant_jobs as j
          where j.id = (message.body ->> 'job_id')::uuid;
        if not found then
          perform pgmq.delete('assistant_photo_reads', message.msg_id);
          continue;
        end if;
        if not pg_try_advisory_xact_lock(hashtextextended(job.user_id::text, 7)) then
          perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
          continue;
        end if;
        select p.* into photo from private.assistant_job_photos as p
          where p.job_id = job.id and p.position = (message.body ->> 'position')::integer;
        if not found or photo.status <> 'queued' or photo.message_id <> message.msg_id
            or job.status <> 'running' then
          perform pgmq.delete('assistant_photo_reads', message.msg_id);
          continue;
        end if;
        if (select count(*) from private.assistant_job_steps as s
            where s.user_id = job.user_id and s.outcome is null
              and s.created_at > now() - interval '150 seconds') >= 3 then
          perform pgmq.set_vt('assistant_photo_reads', message.msg_id, 5);
          continue;
        end if;
        select b.daily_tokens into budget from private.assistant_token_budgets as b
          where b.plan = job.plan;
        if photo.attempts >= 3
            or (budget is not null and private.assistant_tokens_today(job.user_id) >= budget) then
          update private.assistant_job_photos as p
            set status = case when photo.attempts >= 3 then 'failed' else 'skipped' end,
              message_id = null
            where p.job_id = job.id and p.position = photo.position;
          perform pgmq.delete('assistant_photo_reads', message.msg_id);
          perform private.end_assistant_job_if_read(job.id);
          continue;
        end if;
        update private.assistant_job_photos as p set attempts = p.attempts + 1
          where p.job_id = job.id and p.position = photo.position;
        insert into private.assistant_job_steps (user_id, job_id, position, plan, configuration_id)
          values (job.user_id, job.id, photo.position, job.plan, job.configuration_id)
          returning assistant_job_steps.id into step;
        select c.* into config from private.assistant_configurations as c
          where c.id = job.configuration_id;
        return query select 'step'::text, null::bigint, step, job.id, job.user_id, photo.photo_id,
          photo.position, photo.attempts + 1, job.plan, config.id,
          coalesce(config.reading_provider, config.provider),
          coalesce(config.reading_model, config.model),
          coalesce(config.reading_effort, config.reasoning_effort), job.instructions;
        return;
      end loop;
    end;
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
    $$
  $sql$;
  drop function private.web_searches_month(uuid);
  drop function private.ai_cost_spent(uuid, text);
  drop function private.ai_cost_month(uuid);
  drop function private.ai_month_start();
  drop table private.ai_cost_settings;
  drop table private.ai_cost_limits;
end;
$revert$;

revoke all on function private.revert_ai_cost_limits() from public, anon, authenticated;
