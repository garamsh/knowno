-- What each study day asked of a user and how much of it they finished (ADR 0331,
-- `server-study.md` §Study goals), synced between the phone and the web.
--
-- Additive: it creates one table and one function, and changes no row. A day without a row is
-- counted from its answers, as every day until now.
--
-- Revert, while no client writes it: drop the function and the table.

-- One study day of a user: how many cards its plan held, how many of them were finished, and
-- whether the plan was finished at any time in it. A day with a goal of 0 not [met] held no card.
create table public.study_goals (
  user_id uuid not null references auth.users on delete cascade,
  -- The day's date where the user was, from 04:00 to 04:00.
  day date not null,
  goal integer not null check (goal >= 0),
  finished integer not null check (finished between 0 and goal),
  met boolean not null,
  updated_at timestamptz not null,
  revision bigint not null,
  primary key (user_id, day)
);

create index study_goals_user_id_revision on public.study_goals (user_id, revision);

create trigger set_revision before insert or update on public.study_goals
  for each row execute function private.set_revision();

alter table public.study_goals enable row level security;

-- A user reads its own rows; writes go through save_study_goals alone, which merges two devices'.
revoke all on public.study_goals from anon, authenticated;
grant select on public.study_goals to authenticated;
create policy study_goals_select on public.study_goals for select to authenticated
  using ((select auth.uid()) = user_id);

-- Stores each of [goals], objects of `day`, `goal`, `finished`, `met` and `updated_at`, one a day,
-- as the caller's, and answers the days it took. A day stays met once either copy is; the counts
-- are the later edit's, but a day that held no card never takes the place of one that did.
--
-- A day that has begun in no time zone, which a device whose clock is ahead writes, is left out of
-- the answer and stops none of the others: a refused request would hold back the rest of a sync.
create function public.save_study_goals(goals jsonb) returns setof date
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    raise exception 'a signed-in user is required' using errcode = '42501';
  end if;
  if (select public.is_suspended()) then
    raise exception 'the account is suspended' using errcode = '42501';
  end if;
  return query
    with taken as (
      select g.day, g.goal, g.finished, g.met, g.updated_at
      from jsonb_to_recordset(save_study_goals.goals)
        as g(day date, goal integer, finished integer, met boolean, updated_at timestamptz)
      -- UTC+14 is the first zone a day begins in.
      where g.day <= (now() at time zone 'UTC' + interval '14 hours'
        - make_interval(hours => public.study_day_start_hour()))::date
    ),
    stored as (
      insert into public.study_goals as s (user_id, day, goal, finished, met, updated_at)
      select (select auth.uid()), t.day, t.goal, t.finished, t.met, t.updated_at
      from taken as t
      on conflict (user_id, day) do update
        set (goal, finished, met, updated_at) = (
          select kept.goal, kept.finished, s.met or excluded.met, kept.updated_at
          from (values
            (s.goal, s.finished, s.updated_at, s.goal > 0 or s.met, 1),
            (excluded.goal, excluded.finished, excluded.updated_at,
              excluded.goal > 0 or excluded.met, 0)
          ) as kept (goal, finished, updated_at, held, stored)
          order by kept.held desc, kept.updated_at desc, kept.stored desc
          limit 1
        )
    )
    select t.day from taken as t;
end;
$$;

revoke all on function public.save_study_goals(jsonb) from public, anon;
grant execute on function public.save_study_goals(jsonb) to authenticated;
