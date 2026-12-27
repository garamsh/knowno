-- What the list of public decks shows and orders by: a deck's subject, icon, colour and photo,
-- whether its owner is the service's own account, and how many people use it, from 10 up. No row
-- changes, so no device pulls a deck again; `copy_count` and `copied` stay for the apps before this.

alter table public.decks add column subject text
  check (subject in ('english', 'other_language', 'science', 'history_society', 'korean', 'other'));
grant insert (subject) on public.decks to authenticated;
grant update (subject) on public.decks to authenticated;

-- The service's own account. Clients hold column grants on this table and none on this one.
alter table public.profiles add column official boolean not null default false;

-- How many people use a public deck, only where that is 10 or more: a smaller number stands
-- nowhere a client can read.
create table public.deck_user_counts (
  deck_id uuid primary key references public.decks on delete cascade,
  users integer not null check (users >= 10)
);
revoke all on public.deck_user_counts from public, anon, authenticated, service_role;
grant select on public.deck_user_counts to authenticated;
alter table public.deck_user_counts enable row level security;
create policy deck_user_counts_select on public.deck_user_counts for select to authenticated
  using (exists (
    select 1 from public.decks as d
    where d.id = deck_user_counts.deck_id
      and d.visibility = 'public' and not d.hidden and d.deleted_at is null
  ));

create index cards_origin_deck_id_user_id on public.cards (origin_deck_id, user_id)
  where origin_deck_id is not null and deleted_at is null;

-- Counts, for each deck, the people other than its owner who copied it and still hold a live card
-- of it. One transaction, so a run that fails leaves the numbers before it, and a run that finds
-- another at work does nothing.
create function private.count_deck_users() returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not pg_try_advisory_xact_lock(hashtextextended('count_deck_users', 0)) then
    return;
  end if;
  with counted as materialized (
    select k.deck_id, count(*)::integer as users
    from public.deck_copies as k
    join public.decks as d on d.id = k.deck_id
    where k.user_id <> d.user_id and exists (
      select from public.cards as c
      where c.origin_deck_id = k.deck_id and c.user_id = k.user_id and c.deleted_at is null)
    group by k.deck_id
    having count(*) >= 10
  ), gone as (
    delete from public.deck_user_counts as u
      where not exists (select from counted as n where n.deck_id = u.deck_id)
  )
  insert into public.deck_user_counts as u (deck_id, users)
    select n.deck_id, n.users from counted as n
    on conflict on constraint deck_user_counts_pkey do update set users = excluded.users
      where u.users <> excluded.users;
end;
$$;
revoke all on function private.count_deck_users() from public;
select cron.schedule('count-deck-users', '7 * * * *', 'select private.count_deck_users()');

drop function public.list_public_decks(text, text, integer, integer);

-- list_public_decks as 20261019230002_name_public_deck_copies.sql defined it, with the subject to
-- keep to, the sort `used` and the new columns.
create function public.list_public_decks(
  search text default '',
  sort text default 'newest',
  page_size integer default 50,
  page_offset integer default 0,
  in_subject text default null
) returns table (
  id uuid,
  user_id uuid,
  name text,
  description text,
  display_name text,
  card_count bigint,
  copy_count integer,
  published_at timestamptz,
  subject text,
  image_media_id uuid,
  icon text,
  color text,
  official boolean,
  users integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if sort not in ('newest', 'copied', 'used') then
    raise exception 'sort must be newest, copied or used, not %', sort using errcode = '22023';
  end if;
  return query
  select d.id, d.user_id, d.name, d.description, p.display_name,
    (select count(*) from public.cards as c
      where c.user_id = d.user_id and c.deck_id = d.id and c.deleted_at is null),
    d.copy_count, d.published_at, d.subject, d.image_media_id, d.icon, d.color,
    p.official, u.users
  from public.decks as d
  join public.profiles as p on p.user_id = d.user_id
  left join public.deck_user_counts as u on u.deck_id = d.id
  where d.visibility = 'public' and not d.hidden and d.deleted_at is null
    and not exists (
      select 1 from public.user_blocks as b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = d.user_id
    )
    and (in_subject is null or d.subject = in_subject)
    and (
      search = ''
      or strpos(lower(d.name), lower(search)) > 0
      or strpos(lower(coalesce(d.description, '')), lower(search)) > 0
    )
  order by
    case when sort = 'copied' then d.copy_count end desc nulls last,
    case when sort = 'used' then u.users end desc nulls last,
    d.published_at desc,
    d.id
  limit page_size offset page_offset;
end;
$$;

revoke all on function public.list_public_decks(text, text, integer, integer, text) from public, anon;
grant execute on function public.list_public_decks(text, text, integer, integer, text) to authenticated;

-- Puts back what this migration replaced and drops what it added, the subjects users chose with it.
create function private.revert_public_deck_list() returns void
language plpgsql
set search_path = ''
as $revert$
begin
  perform cron.unschedule('count-deck-users');
  drop function private.count_deck_users();
  drop function public.list_public_decks(text, text, integer, integer, text);
  execute $body$
create function public.list_public_decks(
  search text default '',
  sort text default 'newest',
  page_size integer default 50,
  page_offset integer default 0
) returns table (
  id uuid,
  user_id uuid,
  name text,
  description text,
  display_name text,
  card_count bigint,
  copy_count integer,
  published_at timestamptz
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if sort not in ('newest', 'copied') then
    raise exception 'sort must be newest or copied, not %', sort using errcode = '22023';
  end if;
  return query
  select d.id, d.user_id, d.name, d.description, p.display_name,
    (select count(*) from public.cards as c
      where c.user_id = d.user_id and c.deck_id = d.id and c.deleted_at is null),
    d.copy_count, d.published_at
  from public.decks as d
  join public.profiles as p on p.user_id = d.user_id
  where d.visibility = 'public' and not d.hidden and d.deleted_at is null
    and not exists (
      select 1 from public.user_blocks as b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = d.user_id
    )
    and (
      search = ''
      or strpos(lower(d.name), lower(search)) > 0
      or strpos(lower(coalesce(d.description, '')), lower(search)) > 0
    )
  order by
    case when sort = 'copied' then d.copy_count end desc nulls last,
    d.published_at desc,
    d.id
  limit page_size offset page_offset;
end;
$$;
  $body$;
  revoke all on function public.list_public_decks(text, text, integer, integer) from public, anon;
  grant execute on function public.list_public_decks(text, text, integer, integer) to authenticated;
  drop table public.deck_user_counts;
  drop index public.cards_origin_deck_id_user_id;
  alter table public.profiles drop column official;
  alter table public.decks drop column subject;
end;
$revert$;
revoke all on function private.revert_public_deck_list() from public;
