-- A sync push that says a private deck is public is stored with the deck private, where it was
-- refused (ADR 0273). A build that pushes a deck's visibility and still holds as public a deck the
-- server made private had the whole request refused, and stopped syncing.
--
-- Replaces `private.guard_deck_publication`. For a client's write that would make a deck public:
--   - a write that publishes, whose `published_at` is its `updated_at`, is refused as before with
--     SQLSTATE 42501 and `publication_requires_screening`: the publish sheet of those builds writes
--     one time to both, and says the deck is public when the write succeeds;
--   - any other keeps the deck's `visibility`, `published_at`, `publication` and `hidden`, or
--     inserts it private, and its other columns are stored.
-- No client write makes a deck public, as before, and every other writer is as before.
--
-- Changes no row, and no privilege: a replaced function keeps its own.
--
-- Revert: run the `create function private.guard_deck_publication()` statement of
-- `20261110130000_publish_screening.sql` as `create or replace function`.

create or replace function private.guard_deck_publication() returns trigger
language plpgsql
set search_path = ''
as $$
declare
  client boolean := current_user in ('authenticated', 'service_role', 'anon');
  held_visibility text;
  held_published_at timestamptz;
begin
  if client and tg_op = 'INSERT' then
    new.publication := 'private';
    new.hidden := false;
    if new.visibility = 'public' then
      -- An upsert whose row exists takes the values left here to the branch below. The lock is
      -- `set_revision`'s, taken before the row is read, so a publication decided at the same moment
      -- is seen and not undone.
      perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
      select d.visibility, d.published_at into held_visibility, held_published_at
        from public.decks as d where d.id = new.id and d.user_id = new.user_id;
      if held_visibility = 'public' then
        -- The branch below pins the row; the proposed one still has to satisfy the CHECK.
        new.publication := 'public';
      elsif new.published_at = new.updated_at then
        raise exception 'publication_requires_screening' using errcode = '42501';
      else
        new.visibility := 'private';
        new.published_at := held_published_at;
      end if;
    end if;
    return new;
  end if;
  if client then
    if new.visibility = 'public' and old.visibility <> 'public' then
      if new.published_at = new.updated_at then
        raise exception 'publication_requires_screening' using errcode = '42501';
      end if;
      new.visibility := old.visibility;
      new.published_at := old.published_at;
    end if;
    if new.visibility = 'public' then
      new.published_at := old.published_at;
      new.hidden := old.hidden;
      new.publication := old.publication;
      if old.publication = 'public'
        and (new.name is distinct from old.name or new.description is distinct from old.description) then
        new.publication := 'checking';
        new.hidden := true;
      end if;
    elsif old.visibility = 'public' then
      new.publication := 'private';
      new.hidden := false;
    else
      new.publication := old.publication;
      new.hidden := old.hidden;
    end if;
    return new;
  end if;
  if new.visibility = 'public' then
    new.publication := case
      when not new.hidden then 'public'
      when new.publication in ('checking', 'held') then new.publication
      else 'held' end;
  elsif new.publication not in ('private', 'refused') then
    new.publication := 'private';
  end if;
  return new;
end;
$$;
