-- An admin has the features a plan's terms or a day hold closed: refining cards, a note's too,
-- reading a photo again, picking a PDF and reporting a made card (ADR 0358).
--
-- Adds `private.feature_open`, the one judgement of whether a feature is open to a user, and has
-- every function that decides it ask it. Plans, limits, counts and costs hold for an admin as before,
-- and a user who is no admin is answered as before.
--
-- Changes functions only and no row: additive for the deployed web and apps.
--
-- Revert, in this order: create or replace `public.refinement_allowance` as in
-- `20261227090000_refinements.sql`, `public.begin_refinement` as in
-- `20261227093000_ai_cost_limits.sql`, `public.mark_photo` and `private.reread_plan` as in
-- `20261227094000_rereads.sql`, `public.extraction_allowance` as in `20261227096000_photo_terms.sql`
-- and `private.cap_card_reports` as in `20261227099000_early_card_reports.sql`, then
-- `drop function private.feature_open(uuid, boolean);`.

-- Whether a feature is open to [user_id]: it is where [open], the plan's term or the day's, says so,
-- and to an admin always.
create function private.feature_open(user_id uuid, open boolean) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(feature_open.open, false)
    or exists (select from private.admins as a where a.user_id = feature_open.user_id);
$$;

revoke all on function private.feature_open(uuid, boolean)
  from public, anon, authenticated, service_role;

-- `public.refinement_allowance` as `20261227090000_refinements.sql` made it, asking `private.feature_open`.
create or replace function public.refinement_allowance(set_ids uuid[] default null)
returns table (open boolean, notes boolean, set_limit integer, used integer)
language sql
stable
security definer
set search_path = ''
as $$
  select private.feature_open((select auth.uid()), t.open),
    private.feature_open((select auth.uid()), t.notes), t.set_limit,
    case when private.card_sets_live((select auth.uid()), refinement_allowance.set_ids)
      then private.refinements_used((select auth.uid()), refinement_allowance.set_ids) end
  from private.entitlement_of((select auth.uid())) as e
  join private.refinement_terms as t on t.plan = e.plan
  where (select auth.uid()) is not null;
$$;

-- `public.begin_refinement` as `20261227093000_ai_cost_limits.sql` made it, asking `private.feature_open`.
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
    when not private.feature_open(begin_refinement.user_id, terms.open) then 'not_open'
    when begin_refinement.set_ids is null then
      case when not private.feature_open(begin_refinement.user_id, terms.notes) then 'plan_required' end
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

-- `public.mark_photo` as `20261227094000_rereads.sql` made it, asking `private.feature_open`.
create or replace function public.mark_photo(usage_id bigint, mark bytea) returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.photo_marks (usage_id, mark)
    select u.id, mark_photo.mark
    from public.extraction_usage as u
    cross join lateral private.entitlement_of(u.user_id) as e
    join private.reread_terms as t on t.plan = e.plan
    where u.id = mark_photo.usage_id and private.feature_open(u.user_id, t.open);
$$;

-- `private.reread_plan` as `20261227094000_rereads.sql` made it, asking `private.feature_open`.
create or replace function private.reread_plan(user_id uuid)
returns table (
  plan text, open boolean, month_limit integer, month_used integer, left_month integer,
  day_limit integer, day_used integer, spent boolean, ready boolean, provider text, model text
)
language sql
stable
security definer
set search_path = ''
as $$
  select e.plan, private.feature_open(reread_plan.user_id, t.open), t.month_limit, r.month,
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

-- `public.extraction_allowance` as `20261227096000_photo_terms.sql` made it, asking `private.feature_open`.
create or replace function public.extraction_allowance()
returns table (
  photo_limit integer, period text, used integer, pick_photos integer, pick_pdf_pages integer,
  pdf_max_mb integer, pdf_open boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select case when private.unlimited((select auth.uid())) then null
      else private.photo_limit((select auth.uid()), e.plan, e.amount, e.period_start) end,
    private.quota_period(e.quota),
    private.photos_counted((select auth.uid()), e.plan, e.period_start),
    t.pick_photos, t.pick_pdf_pages, t.pdf_max_mb,
    -- Null, as the terms are, for a plan without any.
    case when t.plan is not null then private.feature_open((select auth.uid()), t.pdf_open) end
  from private.entitlement_of((select auth.uid())) as e
  left join private.photo_terms as t on t.plan = e.plan
  where (select auth.uid()) is not null
$$;

-- `private.cap_card_reports` as `20261227099000_early_card_reports.sql` made it, asking `private.feature_open`.
create or replace function private.cap_card_reports() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select private.feature_open(new.reporter_id,
        now() >= s.card_reports_from or new.reporter_id = any (s.card_reports_early))
      from private.triage_settings as s) is not true
  then
    raise exception 'card reports are not taken yet' using errcode = '55000';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(new.reporter_id::text, 11));
  if (select count(*) from public.card_reports as r
      where r.reporter_id = new.reporter_id and r.created_at >= private.triage_day_start())
    >= (select s.reporter_daily_cap from private.triage_settings as s)
  then
    raise exception 'the reporter has reached the daily report limit' using errcode = '53400';
  end if;
  return new;
end;
$$;
