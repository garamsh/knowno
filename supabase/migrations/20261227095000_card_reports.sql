-- A report of one card that a model made, sent before the card is saved (Google Play's AI-generated
-- content policy asks for a report inside the app). `deck_reports` cannot hold it: the card belongs
-- to no note yet.
--
-- Adds `public.card_reports`, which keeps the reason and that one card's front and back (the app sends no picture), its
-- reporter-only insert policy, the daily cap trigger and `admin_card_reports`. A signed-in user
-- inserts its own report and reads none; a suspended one inserts nothing. A report goes with its
-- reporter's account. The cap is `private.triage_settings.reporter_daily_cap`, counted apart from
-- the note reports.
--
-- Adds `private.triage_settings.card_reports_from`, the day the privacy policy that covers a card
-- report takes effect: the trigger refuses a report before it, and takes one from it on.
--
-- Changes no row but that new column's: additive for the deployed web and apps.
--
-- Revert: drop `admin_card_reports`, the table `public.card_reports`,
-- `private.cap_card_reports` and the column `private.triage_settings.card_reports_from`.

alter table private.triage_settings
  add column card_reports_from timestamptz not null default '2027-01-04 00:00+09';

create table public.card_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references auth.users on delete cascade,
  reason text not null check (reason in ('inappropriate', 'sexual', 'wrong', 'copyright', 'other')),
  front jsonb not null check (jsonb_typeof(front) = 'array'),
  back jsonb not null check (jsonb_typeof(back) = 'array'),
  created_at timestamptz not null default now(),
  check (octet_length(front::text) + octet_length(back::text) <= 20000)
);

create index card_reports_reporter_id on public.card_reports (reporter_id, created_at);

alter table public.card_reports enable row level security;
revoke all on public.card_reports from anon, authenticated;
grant insert (reason, front, back) on public.card_reports to authenticated;

create policy card_reports_insert on public.card_reports
  for insert to authenticated
  with check ((select auth.uid()) = reporter_id);

create policy card_reports_not_suspended_insert on public.card_reports
  as restrictive for insert to authenticated
  with check (not (select public.is_suspended()));

-- Refuses a report before `card_reports_from`, and one past the day's cap. The lock makes one
-- reporter's concurrent reports count one after another.
create function private.cap_card_reports() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select now() >= s.card_reports_from from private.triage_settings as s) is not true then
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

create trigger card_reports_cap before insert on public.card_reports
  for each row execute function private.cap_card_reports();

revoke all on function private.cap_card_reports() from public, anon, authenticated;

-- The latest 200 card reports, newest first.
create function public.admin_card_reports()
returns table (
  report_id uuid,
  reporter_id uuid,
  reporter_email text,
  reason text,
  front jsonb,
  back jsonb,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return query
  select r.id, r.reporter_id, u.email::text, r.reason, r.front, r.back, r.created_at
  from public.card_reports as r
  join auth.users as u on u.id = r.reporter_id
  order by r.created_at desc, r.id
  limit 200;
end;
$$;

revoke all on function public.admin_card_reports() from public, anon;
grant execute on function public.admin_card_reports() to authenticated;
