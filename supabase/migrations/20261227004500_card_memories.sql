-- FSRS-7 beside FSRS-6 (ADR 0284, `server-study.md` §Card memories): each card's memory under the
-- model its account runs, in a table installed builds neither read nor write, and the account's
-- model over time.
--
-- Additive: it creates `public.schedule_models`, `public.card_memories`, three public and two
-- private functions; has `public.assistant_study_record` read the later of a card's memory and
-- state; and holds every account there is on FSRS-6. It changes no row of any existing table, and no
-- signature or privilege of an existing function.
--
-- Revert, while no client reads the new tables: run the `create function
-- public.assistant_study_record` statement of `20261108160000_assistant_study_record.sql` as
-- `create or replace function`, then drop the five functions and the two tables. Moving an account
-- back to FSRS-6 needs no revert: it is `private.set_schedule_model(account, 6)`.

-- Which model an account's reviews are scheduled with, from [since] on; the latest row at or before
-- a time is in force at it; before the first, and without one, an account runs FSRS-7. Only the server writes it.
create table public.schedule_models (
  user_id uuid not null references auth.users on delete cascade,
  since timestamptz not null check (isfinite(since)),
  model smallint not null check (model in (6, 7)),
  primary key (user_id, since)
);

alter table public.schedule_models enable row level security;
revoke all on public.schedule_models from anon, authenticated;
grant select on public.schedule_models to authenticated;
create policy schedule_models_select on public.schedule_models for select to authenticated
  using ((select auth.uid()) = user_id);

-- A reviewed card's memory, derived from its reviews and its account's schedule_models alone, so any
-- client may rebuild it: [model] computed it over [review_count] reviews, the latest at
-- [last_review]. FSRS-7 alone has a [stability_fast]. [due] is what the model in force at
-- [last_review] gave, so switching models moves no due time.
create table public.card_memories (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  card_id uuid not null,
  model smallint not null check (model in (6, 7)),
  stability double precision not null
    check (stability >= 0.0001 and stability < 'Infinity'::double precision),
  stability_fast double precision
    check (stability_fast >= 0.0001 and stability_fast < 'Infinity'::double precision),
  difficulty double precision not null check (difficulty between 1 and 10),
  last_review timestamptz not null,
  due timestamptz not null,
  review_count integer not null check (review_count > 0),
  updated_at timestamptz not null,
  revision bigint not null,
  primary key (user_id, card_id),
  constraint card_memories_user_id_card_id_fkey
    foreign key (user_id, card_id) references public.cards (user_id, id) on delete cascade,
  constraint card_memories_stability_fast_model_check
    check ((model = 7) = (stability_fast is not null))
);

create trigger set_revision before insert or update on public.card_memories
  for each row execute function private.set_revision();

alter table public.card_memories enable row level security;
revoke all on public.card_memories from anon, authenticated;
grant select, insert, update, delete on public.card_memories to authenticated;
create policy card_memories_select on public.card_memories for select to authenticated
  using ((select auth.uid()) = user_id);
create policy card_memories_insert on public.card_memories for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy card_memories_update on public.card_memories for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy card_memories_delete on public.card_memories for delete to authenticated
  using ((select auth.uid()) = user_id);
create policy card_memories_not_suspended_insert on public.card_memories as restrictive
  for insert to authenticated with check (not (select public.is_suspended()));
create policy card_memories_not_suspended_update on public.card_memories as restrictive
  for update to authenticated
  using (not (select public.is_suspended())) with check (not (select public.is_suspended()));
create policy card_memories_not_suspended_delete on public.card_memories as restrictive
  for delete to authenticated using (not (select public.is_suspended()));

-- The model in force for the caller now.
create function public.schedule_model() returns smallint
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (select s.model from public.schedule_models as s
      where s.user_id = (select auth.uid())
      order by s.since desc limit 1),
    7::smallint)
$$;

-- Up to [max_cards], at most 500, of the caller's live cards whose memory is missing or does not
-- cover their reviews under the model in force, in card id order from the first after
-- [after_card_id], each with its answers, oldest first: what the web folds before it reads
-- card_memories. A build that writes no memory, or a write cut short, leaves such cards. A rating
-- changed after the memory was stored shows as a later revision. A card whose memory the caller
-- cannot store stays stale, so a caller reads on from the last card_id it got until none is left.
create function public.stale_card_memories(
  max_cards integer default 500,
  after_card_id uuid default null
)
returns table (
  card_id uuid,
  ratings text[],
  reviewed_at timestamptz[],
  fuzz_factors double precision[]
)
language sql
stable
security invoker
set search_path = ''
as $$
  with answered as (
    select r.card_id, count(*) as reviews, max(r.revision) as revision
    from public.reviews as r
    where r.user_id = (select auth.uid())
      and (stale_card_memories.after_card_id is null
        or r.card_id > stale_card_memories.after_card_id)
    group by r.card_id
  ),
  stale as (
    select a.card_id
    from answered as a
    join public.cards as c
      on c.user_id = (select auth.uid()) and c.id = a.card_id and c.deleted_at is null
    left join public.card_memories as m
      on m.user_id = (select auth.uid()) and m.card_id = a.card_id
    where m.card_id is null or m.model <> (select public.schedule_model())
      or m.review_count <> a.reviews or m.revision < a.revision
    order by a.card_id
    limit least(greatest(stale_card_memories.max_cards, 1), 500)
  )
  select r.card_id,
    array_agg(r.rating order by r.reviewed_at, r.id),
    array_agg(r.reviewed_at order by r.reviewed_at, r.id),
    array_agg(r.fuzz_factor order by r.reviewed_at, r.id)
  from public.reviews as r
  join stale on stale.card_id = r.card_id
  where r.user_id = (select auth.uid())
  group by r.card_id
  order by r.card_id
$$;

-- study_record_cards over card_memories, for the web's 기록.
create function public.study_record_memories()
returns table (
  card_id uuid,
  model smallint,
  stability double precision,
  stability_fast double precision,
  difficulty double precision,
  last_review timestamptz,
  due timestamptz,
  ratings text[],
  reviewed_at timestamptz[],
  fuzz_factors double precision[]
)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, m.model, m.stability, m.stability_fast, m.difficulty, m.last_review, m.due,
    array_agg(r.rating order by r.reviewed_at, r.id),
    array_agg(r.reviewed_at order by r.reviewed_at, r.id),
    array_agg(r.fuzz_factor order by r.reviewed_at, r.id)
  from public.cards as c
  join public.decks as d
    on d.user_id = c.user_id and d.id = c.deck_id and d.deleted_at is null
  join public.reviews as r on r.user_id = c.user_id and r.card_id = c.id
  left join public.card_memories as m on m.user_id = c.user_id and m.card_id = c.id
  where c.user_id = (select auth.uid()) and c.deleted_at is null
  group by c.id, m.user_id, m.card_id
  order by c.id
$$;

revoke all on function public.schedule_model(), public.stale_card_memories(integer, uuid),
  public.study_record_memories() from public, anon;
grant execute on function public.schedule_model(), public.stale_card_memories(integer, uuid),
  public.study_record_memories() to authenticated;

-- assistant_study_record as it was, with each card's due time and last review read from whichever of
-- card_memories and card_states holds the later review, card_memories on a tie: an account that
-- studies on installed builds alone has only card_states up to date.
create or replace function public.assistant_study_record(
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
    select assistant_study_record.at - make_interval(days => assistant_study_record.period_days)
        as since,
      ((date_trunc('day', (assistant_study_record.at at time zone
          assistant_study_record.time_zone) - make_interval(hours => public.study_day_start_hour()))
        + interval '1 day' + make_interval(hours => public.study_day_start_hour()))
        at time zone assistant_study_record.time_zone) as day_end
  ),
  mine as (
    select d.id, d.name, d.created_at
    from public.decks as d
    where d.user_id = (select auth.uid()) and d.deleted_at is null
      and (assistant_study_record.deck_id is null or d.id = assistant_study_record.deck_id)
  ),
  held as (
    select c.id, c.deck_id, c.front, c.back, c.template, c.template_version,
      case when m.last_review is null or s.last_review > m.last_review then s.due else m.due end
        as due,
      greatest(m.last_review, s.last_review) as last_review
    from public.cards as c
    join mine on mine.id = c.deck_id
    left join public.card_memories as m on m.user_id = c.user_id and m.card_id = c.id
    left join public.card_states as s on s.user_id = c.user_id and s.card_id = c.id
    where c.user_id = (select auth.uid()) and c.deleted_at is null
  ),
  answered as (
    select h.id, h.deck_id, count(*) as answers,
      count(*) filter (where r.rating = 'good') as known,
      count(*) filter (where r.rating = 'again') as missed
    from held as h
    join public.reviews as r on r.user_id = (select auth.uid()) and r.card_id = h.id
    join bounds on r.reviewed_at >= bounds.since and r.reviewed_at <= assistant_study_record.at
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

-- Holds on FSRS-6 every account without a schedule_models row, for all its reviews; answers how
-- many. Run here, and once more right before the first build that reads card_memories is opened,
-- never after: an account without a row then runs FSRS-7, and this would move it, past reviews
-- included.
create function private.hold_accounts_on_fsrs6() returns bigint
language sql
volatile
set search_path = ''
as $$
  with held as (
    insert into public.schedule_models (user_id, since, model)
    select u.id, 'epoch'::timestamptz, 6 from auth.users as u
    where not exists (select from public.schedule_models as s where s.user_id = u.id)
    returning 1
  )
  select count(*) from held
$$;

-- Moves [account] to [model] from now on; false when it runs it already. Moving it back is the same
-- call with the other model: every client then rebuilds its memories from its reviews.
create function private.set_schedule_model(account uuid, model integer) returns boolean
language plpgsql
volatile
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(account::text, 0));
  if coalesce(
      (select s.model from public.schedule_models as s where s.user_id = account
        order by s.since desc limit 1), 7) = set_schedule_model.model then
    return false;
  end if;
  insert into public.schedule_models (user_id, since, model)
    values (account, clock_timestamp(), set_schedule_model.model);
  return true;
end;
$$;

revoke all on function private.hold_accounts_on_fsrs6(),
  private.set_schedule_model(uuid, integer) from public, anon, authenticated;

select private.hold_accounts_on_fsrs6();
