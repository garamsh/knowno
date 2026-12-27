-- Card memories (ADR 0284): the model in force, held on 6 for the accounts there are and 7 for a new
-- one; which cards are stale, with what answers and in what pages; who reads and writes what, a
-- suspended account and `anon` included; and what a memory must hold.
begin;
select plan(38);

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'a@example.com'),
  ('00000000-0000-4000-8000-00000000000b', 'b@example.com');
create function pg_temp.id(kind text, n int) returns uuid language sql immutable as $$
  select (kind || '0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.a() returns uuid language sql immutable as $$
  select '00000000-0000-4000-8000-00000000000a'::uuid $$;
create function pg_temp.b() returns uuid language sql immutable as $$
  select '00000000-0000-4000-8000-00000000000b'::uuid $$;
create function pg_temp.act_as(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true) $$;
create function pg_temp.remember(n int, model int default 7, reviews int default 1, stability float8 default 1,
  fast float8 default 1) returns void language sql as $$
  insert into public.card_memories (card_id, model, stability, stability_fast, difficulty,
    last_review, due, review_count, updated_at)
  values (pg_temp.id('c', n), model, stability, fast, 5, '2026-12-01', '2026-12-05', reviews, now())
  on conflict (user_id, card_id) do update set model = excluded.model,
    stability_fast = excluded.stability_fast, review_count = excluded.review_count $$;

insert into public.decks (id, user_id, name, created_at, updated_at, revision)
values (pg_temp.id('d', 1), pg_temp.a(), 'a', now(), now(), 0), (pg_temp.id('d', 2), pg_temp.b(), 'b', now(), now(), 0);
insert into public.cards (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at, deleted_at, revision)
select pg_temp.id('c', n), case when n = 9 then pg_temp.b() else pg_temp.a() end,
  pg_temp.id('d', case when n = 9 then 2 else 1 end),
  jsonb_build_array(jsonb_build_object('type', 'text', 'text', n::text)), '[]', 'k' || n, 'manual', now(), now(),
  case when n = 4 then now() end, 0
from generate_series(1, 9) as n;
insert into public.reviews (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at, revision)
select gen_random_uuid(), case when n = 9 then pg_temp.b() else pg_temp.a() end, pg_temp.id('c', n), r, t, 5000, t, 0
from (values (1, 'good', '2026-12-01'::timestamptz), (2, 'again', '2026-12-01'),
  (2, 'good', '2026-12-01 00:02'), (4, 'good', '2026-12-01'), (9, 'good', '2026-12-01')) as v (n, r, t);

select is(private.hold_accounts_on_fsrs6(), 2::bigint, 'it holds the accounts without a model');
select is(private.hold_accounts_on_fsrs6(), 0::bigint, 'and holds none twice');
insert into auth.users (id, email) values ('00000000-0000-4000-8000-00000000000c', 'c@example.com');

set local role authenticated;
select pg_temp.act_as('00000000-0000-4000-8000-00000000000c');
select is(public.schedule_model(), 7::smallint, 'an account made after runs FSRS-7');
select pg_temp.act_as(pg_temp.a());
select is(public.schedule_model(), 6::smallint, 'a held account runs FSRS-6');
select results_eq('select user_id from public.schedule_models', array[pg_temp.a()], 'an account reads its own model alone');
select throws_ok($$ insert into public.schedule_models values (pg_temp.a(), now(), 7) $$, '42501', null, 'no client sets a model');
select throws_ok($$ select private.set_schedule_model(pg_temp.a(), 7) $$, '42501', null, 'nor calls the switch');
reset role;
select is(private.set_schedule_model(pg_temp.a(), 6), false, 'the switch to the model in force changes nothing');
select is(private.set_schedule_model(pg_temp.a(), 7), true, 'the switch to the other moves the account');
select throws_ok($$ select private.set_schedule_model(pg_temp.a(), 5) $$, '23514', null, 'no other model');

-- now() is the transaction's start, before the switch above.
update public.schedule_models set since = now() - interval '1 hour' where user_id = pg_temp.a() and model = 7;
set local role authenticated;
select is(public.schedule_model(), 7::smallint, 'the latest row in force decides');
select results_eq(
  $$ select card_id, ratings, array_length(reviewed_at, 1) from public.stale_card_memories() $$,
  $$ values (pg_temp.id('c', 1), array['good'], 1), (pg_temp.id('c', 2), array['again', 'good'], 2) $$,
  'every reviewed live card of the caller without a memory is stale, with its answers in order');
select is((select count(*) from public.stale_card_memories(1)), 1::bigint, 'at most as many as asked');
select pg_temp.remember(1), pg_temp.remember(2, 7, 2);
select is_empty('select * from public.stale_card_memories()', 'none once the memories are stored');
select pg_temp.remember(2, 7, 1);
select results_eq('select card_id from public.stale_card_memories()', array[pg_temp.id('c', 2)], 'one that covers fewer reviews is');
select pg_temp.remember(2, 6, 2, 1, null);
select results_eq('select card_id from public.stale_card_memories()', array[pg_temp.id('c', 2)], 'and one of the other model');
select pg_temp.remember(2, 7, 2);
update public.reviews set rating = 'again', updated_at = now() where card_id = pg_temp.id('c', 1);
select results_eq('select card_id from public.stale_card_memories()', array[pg_temp.id('c', 1)], 'and one whose review changed since');

select throws_ok($$ select pg_temp.remember(3, 7, 1, 1, null) $$, '23514', null, 'FSRS-7 has a fast stability');
select throws_ok($$ select pg_temp.remember(3, 6) $$, '23514', null, 'FSRS-6 has none');
select throws_ok($$ select pg_temp.remember(3, 7, 1, 'NaN') $$, '23514', null, 'no NaN');
select throws_ok($$ select pg_temp.remember(3, 7, 1, 0.00001) $$, '23514', null, 'nor below the model''s least');
select lives_ok($$ select pg_temp.remember(3, 7, 1, 0.0001, 0.0001) $$, 'the least itself is stored');
select throws_ok($$ select pg_temp.remember(9) $$, '23503', null, 'no memory of another''s card');
select pg_temp.act_as(pg_temp.b());
select is((select count(*) from public.card_memories), 0::bigint, 'another reads none of them');
select pg_temp.act_as(pg_temp.a());

-- A page starts after the last card id of the one before, so a card that stays stale does not hold
-- the later ones back.
reset role;
delete from public.card_memories;
set local role authenticated;
select pg_temp.act_as(pg_temp.a());
select results_eq('select card_id from public.stale_card_memories(1)', array[pg_temp.id('c', 1)],
  'the first page holds the lowest card id');
select results_eq(
  $$select card_id from public.stale_card_memories(1, pg_temp.id('c', 1))$$,
  array[pg_temp.id('c', 2)], 'the next one starts after it, the first card still stale');
select is_empty($$select * from public.stale_card_memories(500, pg_temp.id('c', 2))$$,
  'and the page after the last card is empty');

-- A suspended account stores no memory, so its cards stay stale, and it still pages past them.
select pg_temp.remember(1), pg_temp.remember(2, 7, 2);
reset role;
insert into private.suspensions (user_id, reason) values (pg_temp.a(), 'test');
set local role authenticated;
select throws_ok($$ insert into public.card_memories (card_id, model, stability, stability_fast,
    difficulty, last_review, due, review_count, updated_at)
  values (pg_temp.id('c', 3), 7, 1, 1, 5, now(), now(), 1, now()) $$, '42501', null,
  'a suspended account inserts no memory');
update public.card_memories set difficulty = 9;
delete from public.card_memories;
select results_eq('select difficulty, count(*) from public.card_memories group by difficulty',
  $$ values (5::float8, 2::bigint) $$, 'nor changes or deletes one, while it reads its own');
select is((select count(*) from public.study_record_memories() where stability is not null), 2::bigint,
  'the record reads the memories');
reset role;
delete from private.suspensions;

-- The server sets the revision, and one account changes no other's rows.
select ok((select min(revision) > 0 from public.card_memories), 'a memory takes a server revision');
set local role authenticated;
select pg_temp.act_as(pg_temp.b());
update public.card_memories set difficulty = 9;
delete from public.card_memories;
select is((select array_agg(card_id) from public.study_record_memories()), array[pg_temp.id('c', 9)],
  'the record holds the caller''s cards alone');
reset role;
select results_eq('select difficulty, count(*) from public.card_memories group by difficulty',
  $$ values (5::float8, 2::bigint) $$, 'another account changed and deleted none of them');

set local role anon;
select throws_ok('select * from public.card_memories', '42501', null, 'anon reads no memory');
select throws_ok('select * from public.schedule_models', '42501', null, 'nor a model');
reset role;

select is_empty(
  $$select f, r from unnest(array['private.hold_accounts_on_fsrs6()',
      'private.set_schedule_model(uuid, integer)']) as f,
    unnest(array['public', 'anon', 'authenticated', 'service_role']) as r
    where has_function_privilege(r, f, 'execute')$$,
  'no client role executes a private function');
select is_empty(
  $$select f, r from unnest(array['public.schedule_model()',
      'public.stale_card_memories(integer, uuid)', 'public.study_record_memories()']) as f,
    unnest(array['public', 'anon']) as r
    where has_function_privilege(r, f, 'execute')$$,
  'neither PUBLIC nor anon executes a new function');
select is((select count(*) from unnest(array['public.schedule_model()',
    'public.stale_card_memories(integer, uuid)', 'public.study_record_memories()']) as f
  where has_function_privilege('authenticated', f, 'execute')), 3::bigint,
  'control: authenticated executes each');

select * from finish();
rollback;
