-- Refining cards (ADR 0310): a request to 말랑이's `refine` route is one of its messages, charged as
-- any other, and counts against the refinements its plan gives one set of new cards.
--
-- A set is a photo that made cards: `private.extraction_calls.set_id`, given by
-- `public.open_card_set` when `extract-cards` answers the cards. `private.refinement_terms` holds
-- each plan's terms, set by an admin, and closed for every plan until one opens them.
-- `private.refinements` holds which message refined which sets and whether it changed a card; no
-- text of a card, a request or a material is stored.
--
-- Changes no row: the new column is null on every call recorded before it. Additive.
--
-- Revert, run once against production before `private.revert_assistant_reading_model()` and
-- `private.revert_assistant()` if those are run too: `select private.revert_refinements();`, then
-- `drop function private.revert_refinements();`.

alter table private.extraction_calls add column set_id uuid;

create unique index extraction_calls_set_id on private.extraction_calls (set_id);

-- Each plan's terms: whether it may refine at all, the refinements of one set, null for no limit,
-- and whether it may refine the cards of a note it already has. Who set them and when.
create table private.refinement_terms (
  plan text primary key check (plan in ('free', 'pro', 'max', 'special')),
  open boolean not null,
  set_limit integer check (set_limit between 0 and 1000),
  notes boolean not null,
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now(),
  check (open or not notes)
);

create index refinement_terms_set_by on private.refinement_terms (set_by);

insert into private.refinement_terms (plan, open, set_limit, notes) values
  ('free', false, 10, false), ('pro', false, null, false),
  ('max', false, null, false), ('special', false, null, false);

-- The message that is a refinement: the sets it refined, null for a note's cards; whether it read a
-- photo, so its tokens are the reading model's; and once it ended whether it changed a card, which is
-- what counts.
create table private.refinements (
  message_id bigint primary key references private.assistant_messages on delete cascade,
  set_ids uuid[],
  reads_photo boolean not null,
  changed boolean
);

alter table private.refinement_terms enable row level security;
alter table private.refinements enable row level security;
revoke all on private.refinement_terms, private.refinements
  from public, anon, authenticated, service_role;

-- Names the set of the photo of [usage_id], the same one each time; null for a photo that made no
-- cards or was given back, which `private.photos_counted` leaves uncounted too.
create function public.open_card_set(usage_id bigint) returns uuid
language sql
security definer
set search_path = ''
as $$
  update private.extraction_calls as c
  set set_id = coalesce(c.set_id, gen_random_uuid())
  from public.extraction_usage as u
  where c.usage_id = open_card_set.usage_id and u.id = c.usage_id
    and c.outcome = 'ok' and u.given_back_at is null
  returning c.set_id;
$$;

-- Whether each of [set_ids], 1 to 50, is a set of [user_id]'s made within 7 days.
create function private.card_sets_live(user_id uuid, set_ids uuid[]) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(cardinality(card_sets_live.set_ids) between 1 and 50, false)
    and not exists (
      select from unnest(card_sets_live.set_ids) as asked (id)
      where not exists (
        select from private.extraction_calls as c
        join public.extraction_usage as u on u.id = c.usage_id
        where c.set_id = asked.id and u.user_id = card_sets_live.user_id
          and c.outcome = 'ok' and u.given_back_at is null
          and u.created_at > now() - interval '7 days'));
$$;

-- The refinements of [user_id] that changed a card of any of [set_ids], each counted once.
create function private.refinements_used(user_id uuid, set_ids uuid[]) returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from private.refinements as r
  join private.assistant_messages as m on m.id = r.message_id
  where m.user_id = refinements_used.user_id and r.changed
    and r.set_ids && refinements_used.set_ids;
$$;

-- Begins a refinement of [user_id]: of the cards of [set_ids], or of a note's when it is null. The
-- `verdict` is `started`, with the message recorded through `public.begin_assistant_message` and
-- the configuration serving it, its reading model where [reads_photo]; or why it was refused, with
-- nothing recorded: `not_open`, `plan_required`, `set_not_found`, `refine_limit`, `unavailable`,
-- `rate_limited` or `busy`. No row while the plan has no terms, configuration or budget. It holds
-- the user's assistant lock, so two requests cannot both take the last one.
create function public.begin_refinement(user_id uuid, set_ids uuid[], reads_photo boolean)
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
$$;

-- Records how the refinement [message_id] ended, once: what it used, as
-- `public.finish_assistant_message` records and charges it, and whether it [changed] a card.
create function public.finish_refinement(
  message_id bigint, changed boolean, outcome text, model_calls integer, input_tokens integer,
  output_tokens integer, reasoning_tokens integer, latency_ms integer,
  cache_read_tokens integer, cache_write_tokens integer
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.finish_assistant_message(finish_refinement.message_id, finish_refinement.outcome,
    finish_refinement.model_calls, finish_refinement.input_tokens, finish_refinement.output_tokens,
    finish_refinement.reasoning_tokens, 0, finish_refinement.latency_ms,
    finish_refinement.cache_read_tokens, finish_refinement.cache_write_tokens);
  update private.refinements as r set changed = finish_refinement.changed
    where r.message_id = finish_refinement.message_id;
  if not found then
    raise exception 'message % is no refinement', finish_refinement.message_id
      using errcode = 'P0002';
  end if;
end;
$$;

-- What the caller's plan lets it refine, naming no plan: whether refining is open, whether a note's
-- cards are too, the refinements of one set, null for no limit, and those [set_ids] have had, null
-- without sets the caller may refine.
create function public.refinement_allowance(set_ids uuid[] default null)
returns table (open boolean, notes boolean, set_limit integer, used integer)
language sql
stable
security definer
set search_path = ''
as $$
  select t.open, t.notes, t.set_limit,
    case when private.card_sets_live((select auth.uid()), refinement_allowance.set_ids)
      then private.refinements_used((select auth.uid()), refinement_allowance.set_ids) end
  from private.entitlement_of((select auth.uid())) as e
  join private.refinement_terms as t on t.plan = e.plan
  where (select auth.uid()) is not null;
$$;

-- Each plan's terms, with who set them and when.
create function public.admin_refinement_terms()
returns table (
  plan text, open boolean, set_limit integer, notes boolean, set_by_email text, set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select t.plan, t.open, t.set_limit, t.notes, u.email::text, t.set_at
  from private.refinement_terms as t
  left join auth.users as u on u.id = t.set_by
  order by array_position(array['free', 'pro', 'max', 'special'], t.plan);
end;
$$;

-- Sets [plan]'s terms, a null [set_limit] for no limit, and records them with those before: 'set';
-- 'reauth' without a sign-in within the last 10 minutes, 'unchanged' for the terms it has, 'bad_plan'
-- for a plan that has none, and 'bad_terms' for a limit outside 0 to 1000, a switch left null, or
-- notes open while refining is not, each recording nothing.
create function public.admin_set_refinement_terms(
  plan text, open boolean, set_limit integer, notes boolean
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.refinement_terms;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  select t.* into before from private.refinement_terms as t
    where t.plan = admin_set_refinement_terms.plan
    for update;
  if not found then
    return 'bad_plan';
  end if;
  if admin_set_refinement_terms.open is null or admin_set_refinement_terms.notes is null
    or admin_set_refinement_terms.set_limit not between 0 and 1000
    or (admin_set_refinement_terms.notes and not admin_set_refinement_terms.open)
  then
    return 'bad_terms';
  end if;
  if (before.open, before.set_limit, before.notes) is not distinct from
    (admin_set_refinement_terms.open, admin_set_refinement_terms.set_limit,
      admin_set_refinement_terms.notes)
  then
    return 'unchanged';
  end if;
  update private.refinement_terms as t
    set open = admin_set_refinement_terms.open, set_limit = admin_set_refinement_terms.set_limit,
      notes = admin_set_refinement_terms.notes, set_by = caller, set_at = now()
    where t.plan = before.plan;
  perform private.audit('set_refinement_terms', 'plan', before.plan, jsonb_build_object(
    'open', admin_set_refinement_terms.open, 'open_before', before.open,
    'set_limit', admin_set_refinement_terms.set_limit, 'set_limit_before', before.set_limit,
    'notes', admin_set_refinement_terms.notes, 'notes_before', before.notes));
  return 'set';
end;
$$;

revoke all on function private.card_sets_live(uuid, uuid[]), private.refinements_used(uuid, uuid[])
  from public, anon, authenticated;
revoke all on function public.open_card_set(bigint), public.begin_refinement(uuid, uuid[], boolean),
  public.finish_refinement(
    bigint, boolean, text, integer, integer, integer, integer, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.open_card_set(bigint),
  public.begin_refinement(uuid, uuid[], boolean),
  public.finish_refinement(
    bigint, boolean, text, integer, integer, integer, integer, integer, integer, integer)
  to service_role;
revoke all on function public.refinement_allowance(uuid[]), public.admin_refinement_terms(),
  public.admin_set_refinement_terms(text, boolean, integer, boolean)
  from public, anon;
grant execute on function public.refinement_allowance(uuid[]), public.admin_refinement_terms(),
  public.admin_set_refinement_terms(text, boolean, integer, boolean)
  to authenticated;

-- The revert the header names: drops what this migration made. The message rows stay.
create function private.revert_refinements() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  drop function public.admin_set_refinement_terms(text, boolean, integer, boolean);
  drop function public.admin_refinement_terms();
  drop function public.refinement_allowance(uuid[]);
  drop function public.finish_refinement(
    bigint, boolean, text, integer, integer, integer, integer, integer, integer, integer);
  drop function public.begin_refinement(uuid, uuid[], boolean);
  drop function public.open_card_set(bigint);
  drop function private.refinements_used(uuid, uuid[]);
  drop function private.card_sets_live(uuid, uuid[]);
  drop table private.refinements;
  drop table private.refinement_terms;
  alter table private.extraction_calls drop column set_id;
end;
$revert$;

revoke all on function private.revert_refinements() from public, anon, authenticated;
