-- Adds to study_days_before how many of each study day's new cards were answered "again" first, and
-- how many of its review cards were at their first answer of the day, which the time a card is
-- expected to take is counted by (ADR 0335). The columns it returned keep their names, types and
-- order, so a client reading only them is unaffected.
--
-- A function's returned columns cannot be replaced, so it is dropped and created again, with the
-- privileges it had.
drop function public.study_days_before(text, timestamptz, integer, integer);
create function public.study_days_before(
  time_zone text, before timestamptz, days integer, cap_ms integer
) returns table (
  day_start timestamptz, review_ms bigint, reviews integer, first_ms bigint, first_answers integer,
  review_card_ms bigint, review_cards integer, first_misses integer, review_misses integer
)
language sql
stable
security invoker
set search_path = ''
as $$
  with recursive walk (step, day_start) as (
    select 1, (
      select (date_trunc('day', (max(r.reviewed_at) at time zone study_days_before.time_zone)
          - make_interval(hours => public.study_day_start_hour()))
          + make_interval(hours => public.study_day_start_hour()))
            at time zone study_days_before.time_zone
      from public.reviews as r
      where r.user_id = (select auth.uid())
        and r.reviewed_at < study_days_before.before
    )
    union all
    select w.step + 1, (
      select (date_trunc('day', (max(r.reviewed_at) at time zone study_days_before.time_zone)
          - make_interval(hours => public.study_day_start_hour()))
          + make_interval(hours => public.study_day_start_hour()))
            at time zone study_days_before.time_zone
      from public.reviews as r
      where r.user_id = (select auth.uid())
        and r.reviewed_at < w.day_start
    )
    from walk as w
    where w.step < study_days_before.days and w.day_start is not null
  ),
  answers as (
    select
      (date_trunc('day', (r.reviewed_at at time zone study_days_before.time_zone)
        - make_interval(hours => public.study_day_start_hour()))
        + make_interval(hours => public.study_day_start_hour()))
          at time zone study_days_before.time_zone
        as day_start,
      r.id,
      r.card_id,
      r.rating,
      r.reviewed_at,
      least(r.duration_ms, study_days_before.cap_ms) as ms,
      (
        select min(e.reviewed_at) from public.reviews as e
        where e.user_id = r.user_id and e.card_id = r.card_id
      ) as first_at
    from public.reviews as r
    where r.user_id = (select auth.uid())
      and r.reviewed_at >= (select min(w.day_start) from walk as w)
      and r.reviewed_at < study_days_before.before
  ),
  -- Whether each answer is its card's first of the day, the lower id first of two at one time, as
  -- the clients take them.
  ordered as (
    select a.*, row_number() over (
      partition by a.day_start, a.card_id order by a.reviewed_at, a.id
    ) = 1 as opens
    from answers as a
  )
  select
    a.day_start,
    coalesce(sum(a.ms) filter (where a.first_at < a.reviewed_at), 0)::bigint,
    (count(*) filter (where a.first_at < a.reviewed_at))::integer,
    coalesce(sum(a.ms) filter (where a.first_at = a.reviewed_at), 0)::bigint,
    (count(*) filter (where a.first_at = a.reviewed_at))::integer,
    coalesce(sum(a.ms) filter (where a.first_at < a.day_start), 0)::bigint,
    (count(distinct a.card_id) filter (where a.first_at < a.day_start))::integer,
    (count(*) filter (where a.first_at = a.reviewed_at and a.rating = 'again'))::integer,
    (count(*) filter (where a.opens and a.first_at < a.day_start and a.rating = 'again'))::integer
  from ordered as a
  group by a.day_start
  order by a.day_start
$$;
revoke execute on function public.study_days_before(text, timestamptz, integer, integer)
  from public, anon;
grant execute on function public.study_days_before(text, timestamptz, integer, integer)
  to authenticated, service_role;
