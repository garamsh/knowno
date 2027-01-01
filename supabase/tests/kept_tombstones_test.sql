-- A client's write that would clear the tombstone of a deck or card leaves the row as it was, with
-- a new revision, and the request it came in succeeds (ADR 0382).
begin;
select plan(13);

set local session_replication_role = replica;
insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-0000000000a1', 'a@example.com');
-- The deleted deck was public, as the web app's delete leaves it.
insert into public.decks
  (id, user_id, name, created_at, updated_at, deleted_at, revision, visibility, publication, published_at)
values
  ('d0000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-0000000000a1', 'Deleted',
    '2026-01-01', '2026-01-02', '2026-01-02', 0, 'public', 'public', '2026-01-01'),
  ('d0000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-0000000000a1', 'Live',
    '2026-01-01', '2026-01-01', null, 0, 'private', 'private', null);
insert into public.cards
  (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at, deleted_at, revision)
values
  ('c0000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-0000000000a1',
    'd0000000-0000-4000-8000-000000000002', '[]', '[]', 'gone', 'manual',
    '2026-01-01', '2026-01-02', '2026-01-02', 0),
  ('c0000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-0000000000a1',
    'd0000000-0000-4000-8000-000000000002', '[]', '[]', 'live', 'manual',
    '2026-01-01', '2026-01-01', null, 0);
reset session_replication_role;

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-4000-8000-0000000000a1"}';

-- The upsert the phone sends: a later live copy of a deleted row, with a live one beside it.
select lives_ok($$
  insert into public.cards
    (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at, deleted_at)
  values
    ('c0000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-0000000000a1',
      'd0000000-0000-4000-8000-000000000002', '[]', '[]', 'edited', 'manual',
      '2026-01-01', '2026-01-03', null),
    ('c0000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-0000000000a1',
      'd0000000-0000-4000-8000-000000000002', '[]', '[]', 'edited', 'manual',
      '2026-01-01', '2026-01-03', null)
  on conflict (id) do update set card_key = excluded.card_key,
    updated_at = excluded.updated_at, deleted_at = excluded.deleted_at
$$, 'a request that holds a deleted card succeeds');
select results_eq(
  $$select card_key, updated_at, deleted_at from public.cards
    where id = 'c0000000-0000-4000-8000-000000000001'$$,
  $$values ('gone'::text, '2026-01-02'::timestamptz, '2026-01-02'::timestamptz)$$,
  'the deleted card stays as it was');
select ok(
  (select revision > 0 from public.cards where id = 'c0000000-0000-4000-8000-000000000001'),
  'and takes a new revision, so the device pulls it again');
select results_eq(
  $$select card_key, deleted_at from public.cards
    where id = 'c0000000-0000-4000-8000-000000000002'$$,
  $$values ('edited'::text, null::timestamptz)$$,
  'the live card beside it takes the edit');

select lives_ok($$
  insert into public.decks (id, user_id, name, visibility, created_at, updated_at, deleted_at)
  values ('d0000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-0000000000a1', 'Edited',
    'private', '2026-01-01', '2026-01-03', null)
  on conflict (id) do update set name = excluded.name, visibility = excluded.visibility,
    updated_at = excluded.updated_at, deleted_at = excluded.deleted_at
$$, 'a request that holds a deleted deck succeeds');
select results_eq(
  $$select name, visibility, deleted_at from public.decks
    where id = 'd0000000-0000-4000-8000-000000000001'$$,
  $$values ('Deleted'::text, 'public'::text, '2026-01-02'::timestamptz)$$,
  'the deleted deck stays as it was');
select ok(
  (select revision > 0 from public.decks where id = 'd0000000-0000-4000-8000-000000000001'),
  'with a new revision');
-- A copy that says public is pushed without its visibility, and one pushed as public by a client
-- must not be refused by the publication guard.
select lives_ok($$
  update public.decks set visibility = 'public', deleted_at = null
  where id = 'd0000000-0000-4000-8000-000000000001'
$$, 'an update that would revive a deck is no error');

-- A later tombstone still replaces an earlier one, as between two devices.
update public.cards set updated_at = '2026-01-04', deleted_at = '2026-01-04'
  where id = 'c0000000-0000-4000-8000-000000000001';
select is(
  (select deleted_at from public.cards where id = 'c0000000-0000-4000-8000-000000000001'),
  '2026-01-04'::timestamptz,
  'a deleted card takes a later tombstone');

set local role service_role;
update public.cards set deleted_at = null where id = 'c0000000-0000-4000-8000-000000000001';
update public.decks set deleted_at = null where id = 'd0000000-0000-4000-8000-000000000001';
reset role;
select ok(
  (select deleted_at is not null from public.cards where id = 'c0000000-0000-4000-8000-000000000001'),
  'the server''s functions cannot revive a card either');
select ok(
  (select deleted_at is not null from public.decks where id = 'd0000000-0000-4000-8000-000000000001'),
  'nor a deck');

-- The owner of the database can, to repair data.
update public.cards set deleted_at = null where id = 'c0000000-0000-4000-8000-000000000001';
update public.decks set deleted_at = null where id = 'd0000000-0000-4000-8000-000000000001';
select is(
  (select deleted_at from public.cards where id = 'c0000000-0000-4000-8000-000000000001'),
  null,
  'the database owner can clear a card''s tombstone');
select is(
  (select deleted_at from public.decks where id = 'd0000000-0000-4000-8000-000000000001'),
  null,
  'and a deck''s');

select * from finish();
rollback;
