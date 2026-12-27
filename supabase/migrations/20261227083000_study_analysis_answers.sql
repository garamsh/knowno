-- The web's 분석 (ADR 0319): every answer of the caller, one row per card, in the order given, with
-- the time each took. Cards that are deleted or in a deleted note keep theirs, which count toward
-- the study days and time.
--
-- Additive: it creates `public.study_analysis_answers`. It changes no row, table or function.
-- Revert: `drop function public.study_analysis_answers();`, once no deployed web calls it.
create function public.study_analysis_answers()
returns table (
  card_id uuid,
  ratings text[],
  reviewed_at timestamptz[],
  fuzz_factors double precision[],
  durations integer[]
)
language sql
stable
security invoker
set search_path = ''
as $$
  select r.card_id,
    array_agg(r.rating order by r.reviewed_at, r.id),
    array_agg(r.reviewed_at order by r.reviewed_at, r.id),
    array_agg(r.fuzz_factor order by r.reviewed_at, r.id),
    array_agg(r.duration_ms order by r.reviewed_at, r.id)
  from public.reviews as r
  where r.user_id = (select auth.uid())
  group by r.card_id
  order by r.card_id
$$;

revoke all on function public.study_analysis_answers() from public, anon;
grant execute on function public.study_analysis_answers() to authenticated;
