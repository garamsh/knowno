-- The daily study time a user picks (ADR 0377), synced between the phone and the web.
--
-- Additive: it creates one table and one function, and changes no row. A user without a row has
-- picked no time. study_settings and save_study_settings stay as they are for the builds that use
-- them.
--
-- Revert, while no client calls it: drop the function and the table.

-- A user's picked study time: the minutes a day and when they were last picked, on whichever
-- client.
create table public.study_time_choices (
  user_id uuid primary key references auth.users on delete cascade,
  minutes integer not null check (minutes between 10 and 1440 and minutes % 5 = 0),
  updated_at timestamptz not null,
  revision bigint not null
);

create trigger set_revision before insert or update on public.study_time_choices
  for each row execute function private.set_revision();

alter table public.study_time_choices enable row level security;

-- A user reads its own row; writes go through save_study_time_choice alone.
revoke all on public.study_time_choices from anon, authenticated;
grant select on public.study_time_choices to authenticated;
create policy study_time_choices_select on public.study_time_choices for select to authenticated
  using ((select auth.uid()) = user_id);

-- Stores the caller's [minutes], picked at [updated_at], where the stored row is older or absent,
-- and answers whether it did. It is open to an account when exam mode is, on every plan.
create function public.save_study_time_choice(minutes integer, updated_at timestamptz)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  owner constant uuid := auth.uid();
  written integer;
begin
  if owner is null then
    raise exception 'a signed-in user is required' using errcode = '42501';
  end if;
  if (select public.is_suspended()) then
    raise exception 'the account is suspended' using errcode = '42501';
  end if;
  if not public.exam_mode_open() then
    raise exception 'picking a study time is not open yet' using errcode = '42501';
  end if;
  insert into public.study_time_choices as s (user_id, minutes, updated_at)
    values (owner, save_study_time_choice.minutes, save_study_time_choice.updated_at)
    on conflict (user_id) do update
      set minutes = excluded.minutes, updated_at = excluded.updated_at
      where s.updated_at < excluded.updated_at;
  get diagnostics written = row_count;
  return written > 0;
end;
$$;

revoke all on function public.save_study_time_choice(integer, timestamptz) from public, anon;
grant execute on function public.save_study_time_choice(integer, timestamptz) to authenticated;
