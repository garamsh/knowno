-- What a client may pick at once, and how far a month's photos are read on (ADR 0316). A PDF's page
-- is made a photo on the device and counts as one, so it is read as any photo is.
--
-- `private.photo_terms` holds each plan's photos and PDF pages a pick, a PDF's size, whether PDF is
-- open, closed at first, and the won a month past which a photo is no longer read on.
-- `public.extraction_allowance` answers a client the first four beside its limit. Each photo's
-- tokens are recorded, 0 for the photos before this, and whether its page was `stopped` there, and
-- `public.photo_read_on` answers whether the
-- month's cost of them, at `private.model_prices`, is under the plan's. A photo's first read is held
-- by its plan's photo limit alone.
--
-- Changes no existing row: additive. Replaces `finish_extraction`, `record_resumed_extraction` and
-- `extraction_allowance`.
--
-- Revert, run once against production after the `extract-cards` bundle went back:
-- `select private.revert_photo_terms();`, then `drop function private.revert_photo_terms();`. It
-- runs before `private.revert_ai_cost_limits()`, whose settings price a model without a price.

create table private.photo_terms (
  plan text primary key check (plan in ('free', 'pro', 'max', 'special')),
  pick_photos integer not null check (pick_photos between 1 and 50),
  pick_pdf_pages integer not null check (pick_pdf_pages between 1 and 50),
  -- In 1,048,576 bytes.
  pdf_max_mb integer not null check (pdf_max_mb between 1 and 100),
  pdf_open boolean not null,
  -- Null for no limit.
  read_on_krw integer check (read_on_krw between 0 and 10000000),
  set_by uuid references auth.users on delete set null,
  set_at timestamptz not null default now()
);

create index photo_terms_set_by on private.photo_terms (set_by);

alter table private.photo_terms enable row level security;
revoke all on private.photo_terms from public, anon, authenticated, service_role;

insert into private.photo_terms
  (plan, pick_photos, pick_pdf_pages, pdf_max_mb, pdf_open, read_on_krw) values
  ('free', 1, 1, 10, false, 1000), ('pro', 10, 20, 20, false, 1000),
  ('max', 10, 20, 20, false, null), ('special', 10, 20, 20, false, null);

-- What a photo's calls used, those of the requests that read it on added.
alter table private.extraction_calls
  add column input_tokens integer not null default 0 check (input_tokens >= 0),
  add column output_tokens integer not null default 0 check (output_tokens >= 0),
  add column cache_read_tokens integer not null default 0 check (cache_read_tokens >= 0),
  -- Whether the page is known to go on and was read no further for the month's won.
  add column stopped boolean not null default false;

drop function public.finish_extraction(
  bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid);
drop function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid);
drop function public.extraction_allowance();

-- `finish_extraction` and `record_resumed_extraction` as `20261101150000_extraction_continuation.sql`
-- made them, with the tokens and `stopped`.
create function public.finish_extraction(
  usage_id bigint,
  outcome text,
  attempts integer,
  latency_ms integer,
  cards_returned integer,
  cards_dropped integer,
  failures text[],
  truncated boolean default null,
  continuations integer default null,
  cursor uuid default null,
  input_tokens integer default 0,
  output_tokens integer default 0,
  cache_read_tokens integer default 0,
  stopped boolean default false
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update private.extraction_calls as c
  set outcome = finish_extraction.outcome,
    attempts = finish_extraction.attempts,
    latency_ms = finish_extraction.latency_ms,
    cards_returned = finish_extraction.cards_returned,
    cards_dropped = finish_extraction.cards_dropped,
    failures = finish_extraction.failures,
    truncated = finish_extraction.truncated,
    continuations = finish_extraction.continuations,
    input_tokens = finish_extraction.input_tokens,
    output_tokens = finish_extraction.output_tokens,
    cache_read_tokens = finish_extraction.cache_read_tokens,
    stopped = finish_extraction.stopped
  where c.usage_id = finish_extraction.usage_id and c.outcome is null;
  if not found then
    raise exception 'no unfinished extraction call %', finish_extraction.usage_id
      using errcode = 'P0002';
  end if;
  if finish_extraction.cursor is not null then
    insert into private.extraction_cursors (token, usage_id, expires_at)
      values (finish_extraction.cursor, finish_extraction.usage_id, now() + interval '10 minutes')
      on conflict on constraint extraction_cursors_usage_id_key do update set token = excluded.token, expires_at = excluded.expires_at;
  end if;
end;
$$;

create function public.record_resumed_extraction(
  usage_id bigint,
  continuations integer,
  cards_returned integer,
  truncated boolean,
  cursor uuid default null,
  input_tokens integer default 0,
  output_tokens integer default 0,
  cache_read_tokens integer default 0,
  stopped boolean default false
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update private.extraction_calls as c
  set continuations = coalesce(c.continuations, 0) + record_resumed_extraction.continuations,
    resumes = coalesce(c.resumes, 0) + 1,
    cards_returned = c.cards_returned + record_resumed_extraction.cards_returned,
    truncated = record_resumed_extraction.truncated,
    input_tokens = c.input_tokens + record_resumed_extraction.input_tokens,
    output_tokens = c.output_tokens + record_resumed_extraction.output_tokens,
    cache_read_tokens = c.cache_read_tokens + record_resumed_extraction.cache_read_tokens,
    stopped = record_resumed_extraction.stopped
  where c.usage_id = record_resumed_extraction.usage_id and c.outcome is not null;
  if not found then
    raise exception 'no finished extraction call %', record_resumed_extraction.usage_id
      using errcode = 'P0002';
  end if;
  if record_resumed_extraction.cursor is not null then
    insert into private.extraction_cursors (token, usage_id, expires_at)
      values (record_resumed_extraction.cursor, record_resumed_extraction.usage_id,
        now() + interval '10 minutes')
      on conflict on constraint extraction_cursors_usage_id_key do update set token = excluded.token, expires_at = excluded.expires_at;
  end if;
end;
$$;

-- `extraction_allowance` as `20261227080000_gifts.sql` made it, with what may be picked at once.
create function public.extraction_allowance()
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
    t.pick_photos, t.pick_pdf_pages, t.pdf_max_mb, t.pdf_open
  from private.entitlement_of((select auth.uid())) as e
  left join private.photo_terms as t on t.plan = e.plan
  where (select auth.uid()) is not null
$$;

revoke all on function public.finish_extraction(
  bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid, integer, integer, integer, boolean)
  from public, anon, authenticated;
grant execute on function public.finish_extraction(
  bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid, integer, integer, integer, boolean)
  to service_role;
revoke all on function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid, integer, integer, integer, boolean)
  from public, anon, authenticated;
grant execute on function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid, integer, integer, integer, boolean)
  to service_role;
revoke all on function public.extraction_allowance() from public, anon;
grant execute on function public.extraction_allowance() to authenticated;

-- The won [user_id]'s photos cost since the 1st of the month in Asia/Seoul, each at its model's price
-- as `private.ai_cost_month` finds it.
create function private.photo_cost_month(user_id uuid) returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum((
    (c.input_tokens - least(c.cache_read_tokens, c.input_tokens))
      * coalesce(p.input_usd, x.input_usd)
    + least(c.cache_read_tokens, c.input_tokens) * coalesce(p.cache_read_usd, x.cache_read_usd)
    + c.output_tokens * coalesce(p.output_usd, x.output_usd)
  ) / 1000000 * x.krw_per_usd), 0)
  from public.extraction_usage as u
  join private.extraction_calls as c on c.usage_id = u.id
  cross join private.ai_cost_settings as x
  left join lateral (
    select y.* from private.model_prices as y
    where y.provider = c.provider and y.model = c.model
    order by y.starts_at <= u.created_at desc,
      abs(extract(epoch from y.starts_at - u.created_at)), y.id desc
    limit 1
  ) as p on true
  where u.user_id = photo_cost_month.user_id
    and u.created_at >= date_trunc('month', now(), 'Asia/Seoul');
$$;

revoke all on function private.photo_cost_month(uuid)
  from public, anon, authenticated, service_role;

-- Whether [user_id]'s photos are read on past their first read.
create function public.photo_read_on(user_id uuid) returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
    select from private.entitlement_of(photo_read_on.user_id) as e
    join private.photo_terms as t on t.plan = e.plan
    where private.photo_cost_month(photo_read_on.user_id) >= t.read_on_krw);
$$;

revoke all on function public.photo_read_on(uuid) from public, anon, authenticated;
grant execute on function public.photo_read_on(uuid) to service_role;

-- Each plan's terms, with who set them and when.
create function public.admin_photo_terms()
returns table (
  plan text, pick_photos integer, pick_pdf_pages integer, pdf_max_mb integer, pdf_open boolean,
  read_on_krw integer, set_by_email text, set_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select t.plan, t.pick_photos, t.pick_pdf_pages, t.pdf_max_mb, t.pdf_open, t.read_on_krw,
    u.email::text, t.set_at
  from private.photo_terms as t
  left join auth.users as u on u.id = t.set_by
  order by array_position(array['free', 'pro', 'max', 'special'], t.plan);
end;
$$;

-- Sets [plan]'s terms, a null [read_on_krw] for no limit, and records them with those before:
-- 'set'; 'reauth' without a sign-in within the last 10 minutes, 'unchanged' for the terms it has,
-- 'bad_plan' for a plan that has none, and 'bad_terms' for another null or a number outside the
-- table's bounds, each recording nothing.
create function public.admin_set_photo_terms(
  plan text, pick_photos integer, pick_pdf_pages integer, pdf_max_mb integer, pdf_open boolean,
  read_on_krw integer
) returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller uuid := private.require_admin();
  before private.photo_terms;
begin
  if not private.signed_in_recently() then
    return 'reauth';
  end if;
  select t.* into before from private.photo_terms as t
    where t.plan = admin_set_photo_terms.plan
    for update;
  if not found then
    return 'bad_plan';
  end if;
  if admin_set_photo_terms.pdf_open is null
    or admin_set_photo_terms.pick_photos is null
    or admin_set_photo_terms.pick_photos not between 1 and 50
    or admin_set_photo_terms.pick_pdf_pages is null
    or admin_set_photo_terms.pick_pdf_pages not between 1 and 50
    or admin_set_photo_terms.pdf_max_mb is null
    or admin_set_photo_terms.pdf_max_mb not between 1 and 100
    or admin_set_photo_terms.read_on_krw not between 0 and 10000000
  then
    return 'bad_terms';
  end if;
  if (before.pick_photos, before.pick_pdf_pages, before.pdf_max_mb, before.pdf_open,
      before.read_on_krw) is not distinct from
    (admin_set_photo_terms.pick_photos, admin_set_photo_terms.pick_pdf_pages,
      admin_set_photo_terms.pdf_max_mb, admin_set_photo_terms.pdf_open,
      admin_set_photo_terms.read_on_krw)
  then
    return 'unchanged';
  end if;
  update private.photo_terms as t
    set pick_photos = admin_set_photo_terms.pick_photos,
      pick_pdf_pages = admin_set_photo_terms.pick_pdf_pages,
      pdf_max_mb = admin_set_photo_terms.pdf_max_mb, pdf_open = admin_set_photo_terms.pdf_open,
      read_on_krw = admin_set_photo_terms.read_on_krw, set_by = caller, set_at = now()
    where t.plan = before.plan;
  perform private.audit('set_photo_terms', 'plan', before.plan, jsonb_build_object(
    'pick_photos', admin_set_photo_terms.pick_photos, 'pick_photos_before', before.pick_photos,
    'pick_pdf_pages', admin_set_photo_terms.pick_pdf_pages,
    'pick_pdf_pages_before', before.pick_pdf_pages,
    'pdf_max_mb', admin_set_photo_terms.pdf_max_mb, 'pdf_max_mb_before', before.pdf_max_mb,
    'pdf_open', admin_set_photo_terms.pdf_open, 'pdf_open_before', before.pdf_open,
    'read_on_krw', admin_set_photo_terms.read_on_krw, 'read_on_krw_before', before.read_on_krw));
  return 'set';
end;
$$;

revoke all on function public.admin_photo_terms(),
  public.admin_set_photo_terms(text, integer, integer, integer, boolean, integer)
  from public, anon;
grant execute on function public.admin_photo_terms(),
  public.admin_set_photo_terms(text, integer, integer, integer, boolean, integer)
  to authenticated;

-- The revert in the header: the three functions as the migrations before made them.
create function private.revert_photo_terms() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  drop function public.admin_set_photo_terms(text, integer, integer, integer, boolean, integer);
  drop function public.admin_photo_terms();
  drop function public.photo_read_on(uuid);
  drop function private.photo_cost_month(uuid);
  drop function public.finish_extraction(
    bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid, integer, integer, integer, boolean);
  drop function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid, integer, integer, integer, boolean);
  drop function public.extraction_allowance();
  execute $sql$
    create function public.finish_extraction(
      usage_id bigint,
      outcome text,
      attempts integer,
      latency_ms integer,
      cards_returned integer,
      cards_dropped integer,
      failures text[],
      truncated boolean default null,
      continuations integer default null,
      cursor uuid default null
    )
    returns void
    language plpgsql
    security definer
    set search_path = ''
    as $$
    begin
      update private.extraction_calls as c
      set outcome = finish_extraction.outcome,
        attempts = finish_extraction.attempts,
        latency_ms = finish_extraction.latency_ms,
        cards_returned = finish_extraction.cards_returned,
        cards_dropped = finish_extraction.cards_dropped,
        failures = finish_extraction.failures,
        truncated = finish_extraction.truncated,
        continuations = finish_extraction.continuations
      where c.usage_id = finish_extraction.usage_id and c.outcome is null;
      if not found then
        raise exception 'no unfinished extraction call %', finish_extraction.usage_id
          using errcode = 'P0002';
      end if;
      if finish_extraction.cursor is not null then
        insert into private.extraction_cursors (token, usage_id, expires_at)
          values (finish_extraction.cursor, finish_extraction.usage_id, now() + interval '10 minutes')
          on conflict on constraint extraction_cursors_usage_id_key do update set token = excluded.token, expires_at = excluded.expires_at;
      end if;
    end;
    $$
  $sql$;
  execute $sql$
    create function public.record_resumed_extraction(
      usage_id bigint,
      continuations integer,
      cards_returned integer,
      truncated boolean,
      cursor uuid default null
    )
    returns void
    language plpgsql
    security definer
    set search_path = ''
    as $$
    begin
      update private.extraction_calls as c
      set continuations = coalesce(c.continuations, 0) + record_resumed_extraction.continuations,
        resumes = coalesce(c.resumes, 0) + 1,
        cards_returned = c.cards_returned + record_resumed_extraction.cards_returned,
        truncated = record_resumed_extraction.truncated
      where c.usage_id = record_resumed_extraction.usage_id and c.outcome is not null;
      if not found then
        raise exception 'no finished extraction call %', record_resumed_extraction.usage_id
          using errcode = 'P0002';
      end if;
      if record_resumed_extraction.cursor is not null then
        insert into private.extraction_cursors (token, usage_id, expires_at)
          values (record_resumed_extraction.cursor, record_resumed_extraction.usage_id,
            now() + interval '10 minutes')
          on conflict on constraint extraction_cursors_usage_id_key do update set token = excluded.token, expires_at = excluded.expires_at;
      end if;
    end;
    $$
  $sql$;
  execute $sql$
    create function public.extraction_allowance()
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
    $$
  $sql$;
  revoke all on function public.finish_extraction(
    bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid)
    from public, anon, authenticated;
  grant execute on function public.finish_extraction(
    bigint, text, integer, integer, integer, integer, text[], boolean, integer, uuid)
    to service_role;
  revoke all on function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid)
    from public, anon, authenticated;
  grant execute on function public.record_resumed_extraction(bigint, integer, integer, boolean, uuid)
    to service_role;
  revoke all on function public.extraction_allowance() from public, anon;
  grant execute on function public.extraction_allowance() to authenticated;
  alter table private.extraction_calls
    drop column input_tokens, drop column output_tokens, drop column cache_read_tokens,
    drop column stopped;
  drop table private.photo_terms;
end;
$revert$;

revoke all on function private.revert_photo_terms() from public, anon, authenticated;
