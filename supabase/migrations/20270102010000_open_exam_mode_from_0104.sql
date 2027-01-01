-- Exam mode, and the daily study time that opens with it, open to every account from 2027-01-04
-- 00:00 in Korea in place of 2027-01-11 (ADR 0386).
--
-- The function's body alone changes: its grants and private.exam_mode_early stay. It changes no
-- table and no row.
--
-- Revert: replace the function again with 20261227200000's body, whose time is
-- '2027-01-11 00:00+09'. A build that has synced the mode as open closes it again at its next sync.
create or replace function public.exam_mode_open() returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select now() >= '2027-01-04 00:00+09'::timestamptz
    or exists (select from private.exam_mode_early as e where e.user_id = (select auth.uid()));
$$;
