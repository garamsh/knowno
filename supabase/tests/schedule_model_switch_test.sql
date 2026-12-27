-- Switching one account to FSRS-7, back to FSRS-6 and on again (ADR 0284): schedule_models keeps a
-- row for each switch, the account's memories go stale at each and are stored anew, another account
-- is untouched, and no review or card state changes.
begin;
select plan(14);

create function pg_temp.id(kind text, n int) returns uuid language sql immutable as $$
  select (kind || '0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.user(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.act_as(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true) $$;

-- Two accounts, each with two answered cards, their states and their memories under FSRS-6.
insert into auth.users (id, email) values (pg_temp.user(1), 'a@example.com'), (pg_temp.user(2), 'b@example.com');
insert into public.decks (id, user_id, name, created_at, updated_at)
select pg_temp.id('d', u), pg_temp.user(u), 'deck', now(), now() from generate_series(1, 2) as u;
insert into public.cards (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at)
select pg_temp.id('c', u * 10 + n), pg_temp.user(u), pg_temp.id('d', u), '[]', '[]', 'k' || n, 'manual', now(), now()
from generate_series(1, 2) as u, generate_series(1, 2) as n;
insert into public.reviews (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at)
select pg_temp.id('e', u * 10 + n), pg_temp.user(u), pg_temp.id('c', u * 10 + n), 'good', '2026-12-01', 1000, '2026-12-01'
from generate_series(1, 2) as u, generate_series(1, 2) as n;
insert into public.card_states (user_id, card_id, stability, difficulty, last_review, due, updated_at)
select user_id, card_id, 2, 5, reviewed_at, reviewed_at + interval '2 days', reviewed_at from public.reviews;
select private.hold_accounts_on_fsrs6();

-- What a client does with the stale cards, which the engine's values stand in for here.
create function pg_temp.rebuild(u int) returns void language plpgsql as $$
begin
  perform pg_temp.act_as(pg_temp.user(u));
  insert into public.card_memories (user_id, card_id, model, stability, stability_fast, difficulty,
    last_review, due, review_count, updated_at)
  select pg_temp.user(u), s.card_id, public.schedule_model(), 2,
    case when public.schedule_model() = 7 then 1 end, 5,
    s.reviewed_at[cardinality(s.reviewed_at)], s.reviewed_at[cardinality(s.reviewed_at)] + interval '2 days',
    cardinality(s.reviewed_at), now()
  from public.stale_card_memories() as s
  on conflict (user_id, card_id) do update set model = excluded.model,
    stability_fast = excluded.stability_fast, review_count = excluded.review_count;
end;
$$;

create function pg_temp.stale(u int) returns bigint language sql as $$
  select pg_temp.act_as(pg_temp.user(u));
  select count(*) from public.stale_card_memories();
$$;

set local role authenticated;
select pg_temp.rebuild(1), pg_temp.rebuild(2);
reset role;

create temporary table kept as
select 'reviews' as tbl, to_jsonb(r) as val from public.reviews as r
union all select 'card_states', to_jsonb(s) from public.card_states as s
union all select 'other memories', to_jsonb(m) from public.card_memories as m where m.user_id = pg_temp.user(2)
union all select 'other models', to_jsonb(m) from public.schedule_models as m where m.user_id = pg_temp.user(2);
select is((select count(*) from kept), 11::bigint, 'the setup: 4 reviews, 4 states, 2 memories and 1 model');

create function pg_temp.models(u int) returns smallint[] language sql as $$
  select array_agg(model order by since) from public.schedule_models where user_id = pg_temp.user(u) $$;

select is(private.set_schedule_model(pg_temp.user(1), 7), true, 'switched on');
set local role authenticated;
select is(pg_temp.stale(1), 2::bigint, 'both its cards are stale');
select pg_temp.rebuild(1);
select is(pg_temp.stale(1), 0::bigint, 'and none once stored under FSRS-7');
reset role;

select is(private.set_schedule_model(pg_temp.user(1), 6), true, 'switched back');
set local role authenticated;
select is(pg_temp.stale(1), 2::bigint, 'both are stale again');
select pg_temp.rebuild(1);
reset role;
select results_eq(
  'select model, stability_fast from public.card_memories where user_id = pg_temp.user(1)',
  $$ values (6::smallint, null::float8), (6::smallint, null::float8) $$,
  'and stored as FSRS-6 memories');

select is(private.set_schedule_model(pg_temp.user(1), 7), true, 'switched on again');
set local role authenticated;
select is(pg_temp.stale(1), 2::bigint, 'stale once more');
select pg_temp.rebuild(1);
select is(pg_temp.stale(1), 0::bigint, 'and stored');
select is(pg_temp.stale(2), 0::bigint, 'the other account has nothing to store');
reset role;

select is(pg_temp.models(1), array[6, 7, 6, 7]::smallint[], 'each switch is a row, in order');
select is(pg_temp.models(2), array[6]::smallint[], 'the other account keeps its one');
select set_eq(
  $$ select 'reviews', to_jsonb(r) from public.reviews as r
    union all select 'card_states', to_jsonb(s) from public.card_states as s
    union all select 'other memories', to_jsonb(m) from public.card_memories as m where m.user_id = pg_temp.user(2)
    union all select 'other models', to_jsonb(m) from public.schedule_models as m where m.user_id = pg_temp.user(2) $$,
  'select tbl, val from kept',
  'no review, card state or row of the other account changed');

select * from finish();
rollback;
