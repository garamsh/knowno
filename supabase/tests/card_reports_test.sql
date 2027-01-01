-- Card reports: insert-only by their reporter, one card's two sides, capped by the
-- day, taken from `card_reports_from` on and before it from `card_reports_early` and admins alone,
-- read by admins.
begin;
select plan(32);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com'),
  ('00000000-0000-4000-8000-00000000000c', 'c@example.com'),
  ('00000000-0000-4000-8000-00000000000d', 'd@example.com');
insert into private.admins (user_id) values ('00000000-0000-4000-8000-00000000000a');
insert into private.suspensions (user_id, reason, suspended_by) values
  ('00000000-0000-4000-8000-00000000000c', 'spam', '00000000-0000-4000-8000-00000000000a');
update private.triage_settings set reporter_daily_cap = 2;
insert into public.decks
  (id, user_id, name, visibility, published_at, created_at, updated_at) values
  ('d0000000-0000-4000-8000-00000000007a', '00000000-0000-4000-8000-00000000000a', 'French', 'public', now(), now(), now());

select is((select card_reports_from from private.triage_settings), '2027-01-04 00:00+09'::timestamptz,
  'card reports are taken from the day the privacy policy takes effect');
-- now() stands still in a transaction, so the day is moved instead.
update private.triage_settings set card_reports_from = now() + interval '1 microsecond';
set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '55000', null, 'a card report before that day is refused');
select lives_ok(
  $$insert into public.deck_reports (deck_id, reason) values ('d0000000-0000-4000-8000-00000000007a', 'spam')$$,
  'a note report is taken before that day');
reset role;
select is((select count(*) from public.card_reports), 0::bigint, 'the refused report leaves no row');

-- Before that day, with B and the suspended C on the list and A off it.
select is((select card_reports_early from private.triage_settings), '{}'::uuid[],
  'no account reports early by default');
update private.triage_settings set card_reports_early =
  '{00000000-0000-4000-8000-00000000000b,00000000-0000-4000-8000-00000000000c}';
set local role authenticated;
select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  'an account on the list reports before that day');
select throws_ok(
  $$insert into public.card_reports (reporter_id, reason, front, back)
    values ('00000000-0000-4000-8000-00000000000a', 'other', '[]', '[]')$$,
  '42501', null, 'it cannot report in another''s name');
select throws_ok(
  $$insert into public.card_reports (reason, front, back)
    values ('other', jsonb_build_array(repeat('x', 10000)), jsonb_build_array(repeat('y', 10000)))$$,
  '23514', null, 'nor a card past the size cap');
select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  'it reports up to the daily cap');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '53400', null, 'and not past it');
select throws_ok(
  $$select card_reports_early from private.triage_settings$$,
  '42501', null, 'it cannot read the list');
select throws_ok(
  $$update private.triage_settings set card_reports_early = '{}'$$,
  '42501', null, 'nor change it');
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '42501', null, 'a suspended user on the list reports nothing');
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000d","role":"authenticated"}';
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  '55000', null, 'an account off the list is refused before that day');
reset role;
select results_eq(
  $$select reporter_id, count(*) from public.card_reports group by reporter_id$$,
  $$values ('00000000-0000-4000-8000-00000000000b'::uuid, 2::bigint)$$,
  'the refused reports leave no row');
select is(
  (select count(*) from unnest(array['anon', 'authenticated']) as r (role),
    unnest(array['select', 'insert', 'update', 'references']) as p (privilege)
   where has_any_column_privilege(r.role, 'private.triage_settings', p.privilege)),
  0::bigint, 'no client role holds a privilege on any column of the settings');
select ok(
  not has_function_privilege('anon', 'private.cap_card_reports()', 'execute')
  and not has_function_privilege('authenticated', 'private.cap_card_reports()', 'execute'),
  'no client role runs the trigger''s function');
select ok(
  (select prosecdef and proconfig = array['search_path=""'] from pg_proc
   where oid = 'private.cap_card_reports()'::regprocedure),
  'the function runs as its owner with an empty search_path');
delete from public.card_reports;
update private.triage_settings set card_reports_early = '{}';
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}';

update private.triage_settings set card_reports_from = now();
set local role authenticated;
select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '[]', '[]')$$,
  'a card report from that moment on is taken, with no account on the list');
reset role;
delete from public.card_reports;
update private.triage_settings set card_reports_from = now() - interval '1 day';

set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}';

select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('inappropriate', '[{"type":"text"}]', '[]')$$,
  'B reports a card');
select throws_ok(
  $$insert into public.card_reports (reporter_id, reason, front, back)
    values ('00000000-0000-4000-8000-00000000000a', 'other', '[]', '[]')$$,
  '42501', null, 'B cannot report in A''s name');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('boring', '[]', '[]')$$,
  '23514', null, 'a reason no report has is refused');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('spam', '[]', '[]')$$,
  '23514', null, 'spam is a reason of a note report alone');
select throws_ok(
  $$insert into public.card_reports (reason, front, back) values ('other', '{}', '[]')$$,
  '23514', null, 'each side is a list');
select throws_ok(
  $$insert into public.card_reports (reason, front, back)
    values ('other', jsonb_build_array(repeat('x', 10000)), jsonb_build_array(repeat('y', 10000)))$$,
  '23514', null, 'a card past the size cap is refused');
select throws_ok(
  $$select * from public.card_reports$$,
  '42501', null, 'B cannot read reports back');
select lives_ok(
  $$insert into public.card_reports (reason, front, back) values ('wrong', '[]', '[]')$$,
  'B reports a second card as wrong');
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
  $$values ('b@example.com', 'inappropriate'), ('b@example.com', 'wrong')$$,
  'an admin lists the reports with their reporter');

reset role;
select throws_ok(
  $$insert into public.deck_reports (deck_id, reporter_id, reason)
    values (gen_random_uuid(), '00000000-0000-4000-8000-00000000000b', 'wrong')$$,
  '23514', null, 'a note report does not take a made card''s reason');

select * from finish();
rollback;
