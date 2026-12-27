-- Card reports: insert-only by their reporter, one card's two sides, capped by the day, read by admins.
begin;
select plan(11);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.suspensions (user_id, reason, suspended_by) values
  ('00000000-0000-4000-8000-00000000000c', 'spam', '00000000-0000-4000-8000-00000000000a');
update private.triage_settings set reporter_daily_cap = 2;

set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}';

select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('inappropriate', '[{"type":"text"}]', '[]')$$,
  'B reports a card');
select throws_ok(
  $$insert into public.card_reports (reporter_id, reason, front, back)
    values ('00000000-0000-4000-8000-00000000000a', 'spam', '[]', '[]')$$,
  '42501', null, 'B cannot report in A''s name');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('boring', '[]', '[]')$$,
  '23514', null, 'a reason outside a note report''s five is refused');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('spam', '{}', '[]')$$,
  '23514', null, 'each side is a list');
select throws_ok(
  $$insert into public.card_reports (reason, front, back)
    values ('spam', jsonb_build_array(repeat('x', 10000)), jsonb_build_array(repeat('y', 10000)))$$,
  '23514', null, 'a card past the size cap is refused');
select throws_ok(
  $$select * from public.card_reports$$,
  '42501', null, 'B cannot read reports back');
select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  'B reports a second card');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '53400', null, 'the report past the daily cap is refused');
select throws_ok(
  $$select * from public.admin_card_reports()$$,
  '42501', null, 'a user who is no admin cannot list reports');

set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '42501', null, 'a suspended user reports nothing');

set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select results_eq(
  $$select reporter_email, reason from public.admin_card_reports() order by reason$$,
  $$values ('b@example.com', 'inappropriate'), ('b@example.com', 'other')$$,
  'an admin lists the reports with their reporter');

select * from finish();
rollback;
