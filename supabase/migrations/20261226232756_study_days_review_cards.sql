-- Adds each study day's review cards to study_days_before: the cards answered in it that had an
-- answer before it, and the time of every answer to them, which a day's new cards are counted
-- by (ADR 0283). The columns it returned keep their names, types and order, so a client
-- reading only them is unaffected.
--
-- A function's returned columns cannot be replaced, so it is dropped and created again.
drop function public.study_days_before(text, timestamptz, integer, integer);
create function public.study_days_before(
  time_zone text, before timestamptz, days integer, cap_ms integer
) returns table (
  day_start timestamptz, review_ms bigint, reviews integer, first_ms bigint, first_answers integer,
  review_card_ms bigint, review_cards integer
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
      r.card_id,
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
  )
  select
    a.day_start,
    coalesce(sum(a.ms) filter (where a.first_at < a.reviewed_at), 0)::bigint,
    (count(*) filter (where a.first_at < a.reviewed_at))::integer,
    coalesce(sum(a.ms) filter (where a.first_at = a.reviewed_at), 0)::bigint,
    (count(*) filter (where a.first_at = a.reviewed_at))::integer,
    coalesce(sum(a.ms) filter (where a.first_at < a.day_start), 0)::bigint,
    (count(distinct a.card_id) filter (where a.first_at < a.day_start))::integer
  from answers as a
  group by a.day_start
  order by a.day_start
$$;
revoke execute on function public.study_days_before(text, timestamptz, integer, integer)
  from public, anon;
grant execute on function public.study_days_before(text, timestamptz, integer, integer)
  to authenticated, service_role;
