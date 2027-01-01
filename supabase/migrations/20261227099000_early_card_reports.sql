-- Accounts the operator names may report a made card before `card_reports_from`, the day card
-- reports are taken from everyone.
--
-- Adds `private.triage_settings.card_reports_early`, the ids of those accounts, and has
-- `private.cap_card_reports` pass their reports over the day alone: the daily cap, the refusal of a
-- suspended user, the reporter's own name and the size hold for them as for everyone. The list is
-- empty, and an empty one changes nothing. The operator fills it outside the migrations.
--
-- Changes no row but that new column's: additive for the deployed web and apps.
--
-- Revert, in this order: create or replace `private.cap_card_reports` as in
-- `20261227095000_card_reports.sql`, then drop the column
-- `private.triage_settings.card_reports_early`.

alter table private.triage_settings
  add column card_reports_early uuid[] not null default '{}';

-- Refuses a report before `card_reports_from`, unless its reporter is in `card_reports_early`, and
-- one past the day's cap. The lock makes one reporter's concurrent reports count one after another.
create or replace function private.cap_card_reports() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select now() >= s.card_reports_from or new.reporter_id = any (s.card_reports_early)
      from private.triage_settings as s) is not true
  then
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
