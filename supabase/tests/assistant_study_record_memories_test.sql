-- assistant_study_record over card_memories (ADR 0284): on data holding card states and no memory,
-- as every account's is when the migration runs, it answers what it answered before; and with both,
-- each card is read from whichever holds its later review, the memory on a tie.
begin;
select plan(8);

-- The function as 20261108160000_assistant_study_record.sql created it, under another name.
create function public.record_before(
  deck_id uuid default null,
  period_days integer default 30,
  time_zone text default 'Asia/Seoul',
  at timestamptz default now()
) returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with bounds as (
    select record_before.at - make_interval(days => record_before.period_days)
        as since,
      ((date_trunc('day', (record_before.at at time zone
          record_before.time_zone) - make_interval(hours => public.study_day_start_hour()))
        + interval '1 day' + make_interval(hours => public.study_day_start_hour()))
        at time zone record_before.time_zone) as day_end
  ),
  mine as (
    select d.id, d.name, d.created_at
    from public.decks as d
    where d.user_id = (select auth.uid()) and d.deleted_at is null
      and (record_before.deck_id is null or d.id = record_before.deck_id)
  ),
  held as (
    select c.id, c.deck_id, c.front, c.back, c.template, c.template_version,
      s.due, s.last_review
    from public.cards as c
    join mine on mine.id = c.deck_id
    left join public.card_states as s on s.user_id = c.user_id and s.card_id = c.id
    where c.user_id = (select auth.uid()) and c.deleted_at is null
  ),
  answered as (
    select h.id, h.deck_id, count(*) as answers,
      count(*) filter (where r.rating = 'good') as known,
      count(*) filter (where r.rating = 'again') as missed
    from held as h
    join public.reviews as r on r.user_id = (select auth.uid()) and r.card_id = h.id
    join bounds on r.reviewed_at >= bounds.since and r.reviewed_at <= record_before.at
    group by h.id, h.deck_id
  )
  select jsonb_build_object(
    'decks', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', mine.id,
        'name', mine.name,
        'new', (select count(*) from held as h where h.deck_id = mine.id and h.due is null),
        'learning', (select count(*) from held as h where h.deck_id = mine.id
          and h.due is not null and h.due - h.last_review < public.mastered_interval()),
        'mastered', (select count(*) from held as h where h.deck_id = mine.id
          and h.due - h.last_review >= public.mastered_interval()),
        'due', (select count(*) from held as h, bounds
          where h.deck_id = mine.id and h.due < bounds.day_end),
        'answers', (select coalesce(sum(a.answers), 0) from answered as a
          where a.deck_id = mine.id),
        'known', (select coalesce(sum(a.known), 0) from answered as a
          where a.deck_id = mine.id)
      ) order by mine.created_at, mine.id), '[]'::jsonb)
      from mine),
    'missed', (
      select coalesce(jsonb_agg(m.card order by m.misses desc, m.id), '[]'::jsonb)
      from (
        select h.id, a.missed as misses, jsonb_build_object(
          'id', h.id, 'deck_id', h.deck_id, 'misses', a.missed, 'answers', a.answers,
          'front', h.front, 'back', h.back, 'template', h.template,
          'template_version', h.template_version) as card
        from answered as a
        join held as h on h.id = a.id
        where a.missed > 0
        order by a.missed desc, h.id
        limit 50
      ) as m)
  );
$$;

create function pg_temp.id(kind text, n int) returns uuid language sql immutable as $$
  select (kind || '0000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.user(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.act_as(who uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', who, 'role', 'authenticated')::text, true) $$;

-- Three users, each with three decks, the third deleted, and 120 cards: every seventh deleted, a
-- state on all but every fifth, with intervals on both sides of 21 days, and up to four answers.
insert into auth.users (id, email)
select pg_temp.user(u), u || '@example.com' from generate_series(1, 3) as u;
insert into public.decks (id, user_id, name, created_at, updated_at, deleted_at)
select pg_temp.id('d', u * 10 + d), pg_temp.user(u), 'deck ' || d,
  '2026-10-01'::timestamptz + make_interval(mins => d), now(), case when d = 3 then now() end
from generate_series(1, 3) as u, generate_series(1, 3) as d;
insert into public.cards (id, user_id, deck_id, front, back, card_key, source, created_at, updated_at,
  deleted_at)
select pg_temp.id('c', u * 1000 + n), pg_temp.user(u), pg_temp.id('d', u * 10 + 1 + n % 3),
  jsonb_build_array(jsonb_build_object('type', 'text', 'text', n::text)), '[]', 'k' || n, 'manual',
  now(), now(), case when n % 7 = 0 then now() end
from generate_series(1, 3) as u, generate_series(1, 120) as n;
insert into public.card_states (user_id, card_id, stability, difficulty, last_review, due, updated_at)
select pg_temp.user(u), pg_temp.id('c', u * 1000 + n), 1, 5, t, t + make_interval(days => 1 + n % 40), t
from generate_series(1, 3) as u, generate_series(1, 120) as n,
  lateral (select '2026-10-20'::timestamptz + make_interval(hours => (n * 13) % 500) as t) as l
where n % 5 <> 0;
insert into public.reviews (id, user_id, card_id, rating, reviewed_at, duration_ms, updated_at)
select gen_random_uuid(), pg_temp.user(u), pg_temp.id('c', u * 1000 + n),
  case when (n + k) % 3 = 0 then 'again' else 'good' end, t, 1000, t
from generate_series(1, 3) as u, generate_series(1, 120) as n, generate_series(1, 4) as k,
  lateral (select '2026-10-01'::timestamptz + make_interval(days => k * 9, mins => n) as t) as l
where k <= n % 5;
select private.hold_accounts_on_fsrs6();

-- Every record each user can ask for, over a choice of decks, periods, instants and zones.
create function pg_temp.records()
returns table (before jsonb, after jsonb) language plpgsql as $$
declare
  u int;
begin
  for u in 1..3 loop
    perform pg_temp.act_as(pg_temp.user(u));
    return query
      select public.record_before(k.deck, p.days, z.zone, a.at),
        public.assistant_study_record(k.deck, p.days, z.zone, a.at)
      from unnest(array[null, pg_temp.id('d', u * 10 + 1), pg_temp.id('d', u * 10 + 2),
          pg_temp.id('d', u * 10 + 3)]) as k(deck),
        unnest(array[1, 7, 30, 365]) as p(days),
        unnest(array['Asia/Seoul', 'America/Los_Angeles']) as z(zone),
        unnest(array['2026-10-25 12:00Z', '2026-11-08 19:00Z', '2026-12-31 00:00Z']::timestamptz[])
          as a(at);
  end loop;
end;
$$;

set local role authenticated;
create temporary table without_memories as select * from pg_temp.records();
reset role;
select is((select count(*) from without_memories), 288::bigint, 'the setup asked for 288 records');
select ok(
  (select bool_or((before -> 'decks' -> 0 ->> 'due')::int > 0)
      and bool_or((before -> 'decks' -> 0 ->> 'mastered')::int > 0)
      and bool_or((before -> 'decks' -> 0 ->> 'learning')::int > 0)
      and bool_or((before -> 'decks' -> 0 ->> 'new')::int > 0)
      and bool_or(jsonb_array_length(before -> 'missed') > 0)
    from without_memories),
  'the setup: the records hold due, mastered, learning, new and missed cards');
select is((select count(*) from without_memories where before is distinct from after), 0::bigint,
  'without a memory, every record is what it was');

-- A memory of an earlier review than the state's changes nothing.
insert into public.card_memories (user_id, card_id, model, stability, difficulty, last_review, due,
  review_count, updated_at)
select user_id, card_id, 6, 1, 5, last_review - interval '1 second', last_review + interval '1 year',
  1, now()
from public.card_states;
set local role authenticated;
create temporary table older as select * from pg_temp.records();
reset role;
select is((select count(*) from older where before is distinct from after), 0::bigint,
  'a memory of an earlier review is not read');

-- At the same review, and at a later one, the memory is read: a year's interval is mastered.
update public.card_memories as m set last_review = s.last_review, due = s.last_review + interval '1 year'
from public.card_states as s where s.user_id = m.user_id and s.card_id = m.card_id;
select pg_temp.act_as(pg_temp.user(1));
set local role authenticated;
select is(
  (select array[(d ->> 'learning')::int, (d ->> 'due')::int]
    from (select public.assistant_study_record(at => '2026-12-31 00:00Z') -> 'decks' -> 0 as d) as q),
  array[0, 0], 'on a tie the memory is read');
reset role;
update public.card_memories set last_review = last_review + interval '1 day';
set local role authenticated;
select is(
  (select (public.assistant_study_record(at => '2026-12-31 00:00Z') -> 'decks' -> 0 ->> 'learning')::int),
  0, 'and after a later review');
reset role;

-- A card with a memory and no state, as a new client leaves it, is reviewed and not new.
delete from public.card_states;
set local role authenticated;
select is(
  (select (public.assistant_study_record(at => '2026-12-31 00:00Z') -> 'decks' -> 0 ->> 'new')::int),
  (select (public.record_before(at => '2026-12-31 00:00Z') -> 'decks' -> 0 ->> 'new')::int
      - count(*)::int
    from public.card_memories as m
    join public.cards as c on c.user_id = m.user_id and c.id = m.card_id
    where c.deleted_at is null and c.deck_id = pg_temp.id('d', 11)),
  'a card with a memory alone is not new');
select ok(
  (select (public.assistant_study_record(at => '2026-12-31 00:00Z') -> 'decks' -> 0 ->> 'mastered')::int > 0),
  'and is counted by its memory');
reset role;

select * from finish();
rollback;
