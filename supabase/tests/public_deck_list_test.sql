-- What the list of public decks shows: how many people use a deck, only from 10 up and only while
-- it is public; its subject and icon; and the service's own account.
begin;
create extension if not exists dblink with schema extensions;
select plan(40);

create function pg_temp.person(n integer) returns uuid language sql immutable as
  $$select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid$$;
create function pg_temp.deck(n integer) returns uuid language sql immutable as
  $$select ('d0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid$$;
create function pg_temp.as_person(n integer) returns void language sql as
  $$select set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.person(n), 'role', 'authenticated')::text, true)$$;
create function pg_temp.side(words text) returns jsonb language sql immutable as
  $$select jsonb_build_array(jsonb_build_object('type', 'text', 'v', 1, 'id', 'b1',
    'payload', jsonb_build_object('text', words)))$$;
-- Person [n] copies deck [of], [cards] cards of it into a deck of their own.
create function pg_temp.copies(n integer, of integer, cards integer default 2) returns void
language plpgsql as $$
begin
  insert into public.deck_copies (deck_id, user_id)
    values (pg_temp.deck(of), pg_temp.person(n)) on conflict do nothing;
  insert into public.decks (id, user_id, name, created_at, updated_at)
    values (pg_temp.deck(1000 * of + n), pg_temp.person(n), 'Copy', now(), now())
    on conflict do nothing;
  insert into public.cards
    (id, user_id, deck_id, front, back, card_key, source, origin_deck_id, created_at, updated_at)
    select gen_random_uuid(), pg_temp.person(n), pg_temp.deck(1000 * of + n), '[]', '[]', 'k',
      'copy', pg_temp.deck(of), now(), now() from generate_series(1, cards);
end;
$$;
create function pg_temp.users(n integer) returns integer language sql stable as
  $$select u.users from public.deck_user_counts as u where u.deck_id = pg_temp.deck(n)$$;

-- 1 owns the public decks: 1 is used by nine others, 2 and 3 by ten, 4 by none.
insert into auth.users (id, email)
  select pg_temp.person(n), 'p' || n || '@example.com' from generate_series(1, 13) as n;
insert into public.profiles (user_id, display_name)
  select pg_temp.person(n), 'Person ' || n from generate_series(1, 13) as n;
insert into public.decks
  (id, user_id, name, visibility, published_at, copy_count, icon, color, created_at, updated_at)
  select pg_temp.deck(n), pg_temp.person(1), 'Deck ' || n, 'public',
    timestamptz '2026-12-01 09:00+00' + n * interval '1 day', 5 - n,
    case n when 1 then 'layers' when 2 then 'book' end, 'sand', now(), now()
  from generate_series(1, 4) as n;
insert into public.cards
  (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at)
  values ('c0000000-0000-4000-8000-000000000001', pg_temp.person(1), pg_temp.deck(4),
    pg_temp.side('호주'), pg_temp.side('캔버라'), 'k', 'manual', now(), now());
select pg_temp.copies(n, 1) from generate_series(2, 10) as n;
select pg_temp.copies(n, 2) from generate_series(2, 11) as n;
select pg_temp.copies(n, 3) from generate_series(3, 12) as n;
-- The owner's own copy, and a card whose copy was never recorded, count for nothing.
select pg_temp.copies(1, 1);
select pg_temp.copies(13, 1);
delete from public.deck_copies where user_id = pg_temp.person(13);

create temporary table revisions as select id, revision from public.decks;

-- A run that finds another at work. It comes first, since a run here holds the lock to the end of
-- this transaction.
set local statement_timeout = '30s';
select extensions.dblink_connect('other', format(
  'host=%s dbname=%s port=%s user=postgres password=postgres',
  host(inet_server_addr()), current_database(), current_setting('port')));
select extensions.dblink_exec('other', 'begin');
select * from extensions.dblink('other',
  $$select pg_advisory_xact_lock(hashtextextended('count_deck_users', 0))::text$$) as t (x text);
select private.count_deck_users();
select is_empty($$select 1 from public.deck_user_counts$$, 'a run beside another counts nothing');
select extensions.dblink_exec('other', 'rollback');
select extensions.dblink_disconnect('other');

-- The count.
select lives_ok($$select private.count_deck_users()$$, 'the count runs');
select is(pg_temp.users(1), null, 'nine people, the owner and an unrecorded copy are no number');
select is(pg_temp.users(2), 10, 'ten people are ten, each once, however many cards they hold');
select is(pg_temp.users(3), 10, 'people who copied two decks count for each');
select is_empty(
  $$select id, revision from public.decks except select id, revision from revisions$$,
  'counting changes no deck, so no device pulls one again');

select pg_temp.copies(11, 1, 1);
update public.cards set deleted_at = now()
  where id = (select id from public.cards where user_id = pg_temp.person(2)
    and origin_deck_id = pg_temp.deck(2) limit 1);
select private.count_deck_users();
select is(pg_temp.users(1), 10, 'the tenth person brings the number');
select is(pg_temp.users(2), 10, 'a person who deleted some of the cards still uses the deck');

update public.cards set deleted_at = now()
  where user_id = pg_temp.person(2) and origin_deck_id = pg_temp.deck(2);
select private.count_deck_users();
select is(pg_temp.users(2), null, 'below ten the number goes, once a person deleted every card');
select pg_temp.copies(2, 2, 1);
select private.count_deck_users();
select is(pg_temp.users(2), 10, 'and comes back when they copy the deck again');

select pg_temp.copies(12, 2);
select private.count_deck_users();
select is(pg_temp.users(2), 11, 'a number moves with the people');
delete from auth.users where id = pg_temp.person(12);
select private.count_deck_users();
select is(array[pg_temp.users(2), pg_temp.users(3)], array[10, null],
  'a person who left is counted nowhere');
select throws_ok(
  $$insert into public.deck_user_counts (deck_id, users) values (pg_temp.deck(4), 9)$$,
  '23514', null, 'a number below ten cannot be stored');

-- A run that fails.
create function pg_temp.fail() returns trigger language plpgsql as
  $$begin raise exception 'broken'; end$$;
create trigger fail before insert or update on public.deck_user_counts
  for each row execute function pg_temp.fail();
select pg_temp.copies(13, 2);
select throws_ok($$select private.count_deck_users()$$, 'P0001', 'broken', 'a run fails');
select is(array[pg_temp.users(1), pg_temp.users(2)], array[10, 10],
  'and leaves the numbers before it');
drop trigger fail on public.deck_user_counts;
select private.count_deck_users();
select is(pg_temp.users(2), 11, 'and the next one counts them all');
select results_eq(
  $$select schedule, command from cron.job where jobname = 'count-deck-users'$$,
  $$values ('7 * * * *', 'select private.count_deck_users()')$$, 'it runs once an hour');
select is((select indexdef from pg_indexes where indexname = 'cards_origin_deck_id_user_id'),
  'CREATE INDEX cards_origin_deck_id_user_id ON public.cards USING btree (origin_deck_id, user_id) WHERE ((origin_deck_id IS NOT NULL) AND (deleted_at IS NULL))',
  'over the live copied cards alone');

-- The subject.
set local role authenticated;
select pg_temp.as_person(1);
select lives_ok(
  $$update public.decks set subject = 'history_society', updated_at = now()
    where id = pg_temp.deck(4)$$, 'the owner names a deck''s subject');
select is((select publication from public.decks where id = pg_temp.deck(4)), 'public',
  'and the deck stays public');
select throws_ok($$update public.decks set subject = '역사' where id = pg_temp.deck(4)$$,
  '23514', null, 'a subject outside the list is refused');
select lives_ok(
  $$insert into public.decks (id, name, created_at, updated_at)
    values (pg_temp.deck(4), 'Deck 4', now(), now())
    on conflict (id) do update set name = excluded.name, updated_at = excluded.updated_at$$,
  'an app that knows no subject pushes the deck');
select is((select subject from public.decks where id = pg_temp.deck(4)), 'history_society',
  'and its subject stays');

-- The service's own account.
select throws_ok($$update public.profiles set official = true$$, '42501', null,
  'a user cannot say their account is the service''s');
select throws_ok(
  $$insert into public.profiles (user_id, display_name, official)
    values (pg_temp.person(1), 'Mallory', true)$$, '42501', null, 'nor by an insert');
reset role;
set local role service_role;
select lives_ok(
  $$update public.profiles set official = true
    where user_id = '00000000-0000-4000-8000-000000000001'$$, 'the server can');
reset role;

-- The list, as another user reads it.
set local role authenticated;
select pg_temp.as_person(2);
select results_eq(
  $$select name, subject, icon, color, official, users, copy_count
    from public.list_public_decks()$$,
  $$values ('Deck 4', 'history_society', null, 'sand', true, null::integer, 1),
    ('Deck 3', null, null, 'sand', true, null, 2),
    ('Deck 2', null, 'book', 'sand', true, 11, 3),
    ('Deck 1', null, 'layers', 'sand', true, 10, 4)$$,
  'the list, newest first, with each icon as stored and a number from ten up');
select results_eq($$select name from public.list_public_decks(sort => 'used')$$,
  $$values ('Deck 2'), ('Deck 1'), ('Deck 4'), ('Deck 3')$$,
  'most used first, and the decks without a number newest first');
select results_eq(
  $$select name from public.list_public_decks(
    search => '', sort => 'copied', page_size => 100, page_offset => 0)$$,
  $$values ('Deck 1'), ('Deck 2'), ('Deck 3'), ('Deck 4')$$,
  'the call of the apps before this one still answers, most copied first');
select throws_ok($$select * from public.list_public_decks(sort => 'name')$$, '22023', null,
  'any other order is refused');
select results_eq(
  $$select name from public.list_public_decks(in_subject => 'history_society')$$,
  $$values ('Deck 4')$$, 'a subject keeps to its decks');
select is_empty($$select 1 from public.list_public_decks(in_subject => 'other')$$,
  'a deck with no subject is of none, `other` too');

select throws_ok($$update public.deck_user_counts set users = 99$$, '42501', null,
  'a user writes no number');

-- A new icon is nothing to screen: the deck stays public. A new name is, and until the deck is
-- screened again, or once it is private, others read no number of it.
select pg_temp.as_person(1);
update public.decks set icon = 'cover-owl', color = 'sky', updated_at = now()
  where id = pg_temp.deck(2);
select is((select concat_ws('/', publication, hidden, icon) from public.decks
  where id = pg_temp.deck(2)), 'public/f/cover-owl', 'a new icon and colour keep the deck public');
select pg_temp.as_person(2);
select results_eq($$select name, icon from public.list_public_decks(sort => 'used', page_size => 1)$$,
  $$values ('Deck 2', 'cover-owl')$$, 'and in the list, with its number and the new icon');
select pg_temp.as_person(1);
update public.decks set name = 'Deck 2, again', updated_at = now() where id = pg_temp.deck(2);
update public.decks set visibility = 'private', published_at = null, updated_at = now()
  where id = pg_temp.deck(1);
select pg_temp.as_person(2);
select is_empty($$select deck_id from public.deck_user_counts$$,
  'a deck being checked, or made private, takes its number with it');
select results_eq($$select name from public.list_public_decks()$$,
  $$values ('Deck 4'), ('Deck 3')$$, 'and leaves the list');
reset role;

-- The revert.
select lives_ok($$select private.revert_public_deck_list()$$, 'the revert runs');
select is_empty(
  $$select 1 from pg_class where relname in
      ('deck_user_counts', 'cards_origin_deck_id_user_id')
    union all select 1 from pg_attribute where not attisdropped and attname in ('subject', 'official')
      and attrelid in ('public.decks'::regclass, 'public.profiles'::regclass)
    union all select 1 from cron.job where jobname = 'count-deck-users'$$,
  'and leaves nothing it added');
set local role authenticated;
select results_eq($$select name from public.list_public_decks('', 'copied', 100, 0)$$,
  $$values ('Deck 3'), ('Deck 4')$$, 'and so is the list');
reset role;

select * from finish();
rollback;
