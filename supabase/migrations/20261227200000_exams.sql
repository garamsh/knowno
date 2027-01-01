-- Exam mode (ADR 0372): the day of a user's exam and the notes it is on, synced between the phone
-- and the web, and whether the mode is open to a user.
--
-- Additive: it creates two tables and two functions, and changes no row. A user without a row has
-- no exam.
--
-- Revert, while no client calls it: drop the two functions and the two tables.

-- A user's exam: its day where the user was and the notes chosen for it, and when they were last
-- set, on whichever client. Turned off, the row stays with no day and no note, so that a device
-- pulling it learns of it.
create table public.exams (
  user_id uuid primary key references auth.users on delete cascade,
  exam_date date,
  deck_ids uuid[] not null,
  updated_at timestamptz not null,
  revision bigint not null,
  check (case when exam_date is null then cardinality(deck_ids) = 0
    else cardinality(deck_ids) between 1 and 200 end)
);

create trigger set_revision before insert or update on public.exams
  for each row execute function private.set_revision();

alter table public.exams enable row level security;

-- A user reads its own row; writes go through save_exam alone.
revoke all on public.exams from anon, authenticated;
grant select on public.exams to authenticated;
create policy exams_select on public.exams for select to authenticated
  using ((select auth.uid()) = user_id);

-- The accounts exam mode is open to before it is open to all, set from the SQL editor.
create table private.exam_mode_early (
  user_id uuid primary key references auth.users on delete cascade
);

revoke all on private.exam_mode_early from public, anon, authenticated, service_role;

-- Whether exam mode is open to the caller: to every account from 2027-01-11 00:00 in Korea, and
-- before that to those of private.exam_mode_early.
create function public.exam_mode_open() returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select now() >= '2027-01-11 00:00+09'::timestamptz
    or exists (select from private.exam_mode_early as e where e.user_id = (select auth.uid()));
$$;

revoke all on function public.exam_mode_open() from public, anon;
grant execute on function public.exam_mode_open() to authenticated;

-- Stores the caller's exam on [exam_date] over the notes of [deck_ids], or its turning off where
-- [exam_date] is null and [deck_ids] empty, set at [updated_at], where the stored row is older or
-- absent, and answers whether it did.
--
-- An exam's day runs from the day of [updated_at], the day it was set, to two years after it, so
-- that a change made away from the network is taken however late it arrives; the day is the
-- earliest one begun in any time zone, UTC-12. Its notes are the caller's own, deleted ones too: a
-- note deleted on another device must not refuse the change. Turning on, or changing an exam, needs
-- a plan above Free; turning off does not.
create function public.save_exam(exam_date date, deck_ids uuid[], updated_at timestamptz)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  owner constant uuid := auth.uid();
  set_on date;
  written integer;
begin
  if owner is null then
    raise exception 'a signed-in user is required' using errcode = '42501';
  end if;
  if (select public.is_suspended()) then
    raise exception 'the account is suspended' using errcode = '42501';
  end if;
  if not public.exam_mode_open() then
    raise exception 'exam mode is not open yet' using errcode = '42501';
  end if;
  if save_exam.deck_ids is null or save_exam.updated_at is null then
    raise exception 'an exam is missing a part' using errcode = '23502';
  end if;
  if save_exam.exam_date is not null then
    if (select private.feature_open(owner, e.plan <> 'free')
        from private.entitlement_of(owner) as e) is not true
    then
      raise exception 'exam mode needs a paid plan' using errcode = '42501';
    end if;
    set_on := (least(save_exam.updated_at, now()) at time zone 'UTC' - interval '12 hours'
      - make_interval(hours => public.study_day_start_hour()))::date;
    if save_exam.exam_date not between set_on and set_on + interval '2 years 2 days' then
      raise exception 'an exam is from today to two years ahead' using errcode = '23514';
    end if;
    if exists (
      select from unnest(save_exam.deck_ids) as chosen(id)
      where not exists (
        select from public.decks as d where d.id = chosen.id and d.user_id = owner)
    ) then
      raise exception 'an exam is on the user''s own notes' using errcode = '42501';
    end if;
  end if;
  insert into public.exams as s (user_id, exam_date, deck_ids, updated_at)
    values (owner, save_exam.exam_date, save_exam.deck_ids, save_exam.updated_at)
    on conflict (user_id) do update
      set exam_date = excluded.exam_date, deck_ids = excluded.deck_ids,
        updated_at = excluded.updated_at
      where s.updated_at < excluded.updated_at;
  get diagnostics written = row_count;
  return written > 0;
end;
$$;

revoke all on function public.save_exam(date, uuid[], timestamptz) from public, anon;
grant execute on function public.save_exam(date, uuid[], timestamptz) to authenticated;
