-- study_analysis_answers: the caller's answers alone by card, oldest first, a deleted card's included.
begin;
select plan(4);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com');
insert into public.decks (id, user_id, name, created_at, updated_at, revision) values
  ('00000000-0000-4000-8000-0000000000d1', '00000000-0000-4000-8000-00000000000a', 'n', now(), now(), 0),
  ('00000000-0000-4000-8000-0000000000d2', '00000000-0000-4000-8000-00000000000b', 'm', now(), now(), 0);
insert into public.cards
  (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at, deleted_at, revision)
values
  ('00000000-0000-4000-8000-0000000000c1', '00000000-0000-4000-8000-00000000000a',
    '00000000-0000-4000-8000-0000000000d1', '[]', '[]', 'one', 'manual', now(), now(), now(), 0),
  ('00000000-0000-4000-8000-0000000000c2', '00000000-0000-4000-8000-00000000000b',
    '00000000-0000-4000-8000-0000000000d2', '[]', '[]', 'two', 'manual', now(), now(), null, 0);
insert into public.reviews
  (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at, revision)
values
  ('00000000-0000-4000-8000-0000000000f2', '00000000-0000-4000-8000-00000000000a',
    '00000000-0000-4000-8000-0000000000c1', 'good', '2026-10-02 00:00Z', 200, now(), 0),
  ('00000000-0000-4000-8000-0000000000f1', '00000000-0000-4000-8000-00000000000a',
    '00000000-0000-4000-8000-0000000000c1', 'again', '2026-10-01 00:00Z', 100, now(), 0),
  ('00000000-0000-4000-8000-0000000000f3', '00000000-0000-4000-8000-00000000000b',
    '00000000-0000-4000-8000-0000000000c2', 'good', '2026-10-03 00:00Z', 300, now(), 0);

set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select results_eq(
  $$select card_id::text, ratings, durations from public.study_analysis_answers()$$,
  $$values ('00000000-0000-4000-8000-0000000000c1', array['again', 'good'], array[100, 200])$$,
  'the caller''s answers alone, a deleted card''s included, oldest first');

set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select results_eq(
  $$select card_id::text, ratings, durations from public.study_analysis_answers()$$,
  $$values ('00000000-0000-4000-8000-0000000000c2', array['good'], array[300])$$,
  'another account reads its own and none of the first''s');

set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select is_empty('select * from public.study_analysis_answers()',
  'an account with no answer reads none');

set local role anon;
select throws_ok('select * from public.study_analysis_answers()', '42501', null,
  'anon does not execute it');

select * from finish();
rollback;
