-- A sync push of a deck the device still holds as public and the server made private (ADR 0273)
-- is stored with the deck private, its other columns and the other decks of its batch included; a
-- write that publishes is refused; and neither moves a deck's publication, hold or publish time.
-- A push is shaped as PostgREST writes the app's upsert.
begin;
select plan(24);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com');

-- Deck 01 is private, 02 refused, 03 private with a hold and a publish time it keeps, 04 removed
-- from sharing, 05 public, 06 being checked, 07 is B's private deck.
insert into public.decks (id, user_id, name, created_at, updated_at)
  select ('d0000000-0000-4000-8000-00000000000' || n)::uuid,
    ('00000000-0000-4000-8000-00000000000' || case when n = 7 then 'b' else 'a' end)::uuid,
    'Deck ' || n, '2026-01-01', '2026-01-01'
  from generate_series(1, 7) as n;
update public.decks set publication = 'refused' where id = 'd0000000-0000-4000-8000-000000000002';
update public.decks set hidden = true, published_at = '2026-01-02', copy_count = 4
  where id = 'd0000000-0000-4000-8000-000000000003';
insert into private.deck_removals (deck_id, reason)
  values ('d0000000-0000-4000-8000-000000000004', 'copyright');
update public.decks set visibility = 'public', published_at = '2026-01-02'
  where id in ('d0000000-0000-4000-8000-000000000005', 'd0000000-0000-4000-8000-000000000006');
update public.decks set hidden = true, publication = 'checking'
  where id = 'd0000000-0000-4000-8000-000000000006';

-- The state of deck [n], read past row-level security.
create function pg_temp.state(n int) returns text language sql security definer as $$
  select concat_ws('/', publication, visibility, hidden, coalesce(published_at::date::text, '-'), copy_count, name)
  from public.decks where id = ('d0000000-0000-4000-8000-00000000000' || n)::uuid;
$$;

-- Pushes decks [ns] as one request, each public, published and edited at the times given.
create function pg_temp.push(ns int[], name text, published timestamptz, edited timestamptz)
returns void language sql as $$
  insert into public.decks (id, user_id, name, visibility, published_at, created_at, updated_at)
    select ('d0000000-0000-4000-8000-00000000000' || n)::uuid, '00000000-0000-4000-8000-00000000000a',
      push.name, 'public', push.published, '2026-01-01', push.edited
    from unnest(ns) as n
    on conflict (id) do update set user_id = excluded.user_id, name = excluded.name,
      visibility = excluded.visibility, published_at = excluded.published_at,
      created_at = excluded.created_at, updated_at = excluded.updated_at;
$$;

select is(pg_temp.state(2), 'refused/private/f/-/0/Deck 2', 'setup: a refused deck');
select is(pg_temp.state(3), 'private/private/t/2026-01-02/4/Deck 3', 'setup: a private deck with a hold');
select is(pg_temp.state(6), 'checking/public/t/2026-01-02/0/Deck 6', 'setup: a deck being checked');

set local role authenticated;
set local request.jwt.claims to '{"sub":"00000000-0000-4000-8000-00000000000a","role":"authenticated"}';

-- The push of an edited deck, with every state in one request and a deck the server lacks.
select lives_ok($$select pg_temp.push('{1,2,3,4,5,8}', 'Pushed', '2025-12-01', '2026-02-01')$$,
  'a push that says private decks are public is stored');
select is(pg_temp.state(1), 'private/private/f/-/0/Pushed', 'a private deck stays private and takes its name');
select is(pg_temp.state(2), 'refused/private/f/-/0/Pushed', 'a refused deck stays refused');
select is(pg_temp.state(3), 'private/private/t/2026-01-02/4/Pushed',
  'a hold, a publish time and a copy count stay as they were');
select is(pg_temp.state(4), 'private/private/f/-/0/Pushed', 'a deck removed from sharing stays private');
select is(pg_temp.state(5), 'checking/public/t/2026-01-02/0/Pushed',
  'control: a public deck of the same request is updated as before, renamed and so checked again');
select is(pg_temp.state(8), 'private/private/f/-/0/Pushed', 'a deck the server lacks is inserted private');
select is((select updated_at from public.decks where id = 'd0000000-0000-4000-8000-000000000001'),
  '2026-02-01'::timestamptz, 'the edit time is the pushed one, so the device''s next pull takes the server''s row');

select lives_ok($$select pg_temp.push('{6}', 'Pushed', '2025-12-01', '2026-02-01')$$, 'a deck being checked is pushed');
select is(pg_temp.state(6), 'checking/public/t/2026-01-02/0/Pushed', 'and is still being checked');

select lives_ok($$select pg_temp.push('{1}', 'No time', null, '2026-02-02')$$,
  'a push that says public without a publish time is stored');
select is(pg_temp.state(1), 'private/private/f/-/0/No time', 'and leaves the deck private');

select lives_ok(
  $$update public.decks set visibility = 'public', published_at = '2025-12-01', name = 'Updated',
      updated_at = '2026-02-03' where id = 'd0000000-0000-4000-8000-000000000003'$$,
  'an update that says a private deck is public is stored');
select is(pg_temp.state(3), 'private/private/t/2026-01-02/4/Updated', 'and leaves its publication, hold and publish time');

-- A write that publishes: one time in both columns, as the publish sheet writes it.
select throws_ok($$select pg_temp.push('{1}', 'Published', '2026-02-04', '2026-02-04')$$,
  '42501', 'publication_requires_screening', 'publishing a private deck by an upsert is refused');
select throws_ok($$select pg_temp.push('{9}', 'Published', '2026-02-04', '2026-02-04')$$,
  '42501', 'publication_requires_screening', 'and so is inserting a published deck');
select throws_ok(
  $$update public.decks set visibility = 'public', published_at = '2026-02-04', updated_at = '2026-02-04'
    where id = 'd0000000-0000-4000-8000-000000000001'$$,
  '42501', 'publication_requires_screening', 'and so is publishing by an update');
select is(pg_temp.state(1), 'private/private/f/-/0/No time', 'none of which changed the deck');

select throws_ok($$select pg_temp.push('{7}', 'Taken', '2025-12-01', '2026-02-01')$$,
  '42501', null, 'a push of another user''s deck is refused as before');
reset role;

set local role service_role;
select lives_ok($$select pg_temp.push('{1}', 'Service', '2025-12-01', '2026-02-05')$$, 'the service role''s write is stored');
select is(pg_temp.state(1), 'private/private/f/-/0/Service', 'and leaves the deck private');
reset role;

select * from finish();
rollback;
