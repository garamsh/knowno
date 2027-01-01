-- A client's write no longer clears the tombstone of a deck or card (ADR 0382), as a tombstone
-- wins over a live row in the app's merge (app/lib/sync/src/merge.dart).
--
-- Additive: it creates one function and two triggers, and changes no row. Creating a trigger stops
-- writes to its table until the migration commits; the timeout keeps the wait for a running write
-- short, and a migration that gives up changes nothing and is run again.
--
-- Revert: drop both triggers, then private.keep_tombstone().

set lock_timeout = '3s';

-- The row as it was: the write succeeds with the rest of its request, and set_revision, which
-- fires after, gives the row a new revision, so the writer's next pull brings the tombstone.
create function private.keep_tombstone() returns trigger
language plpgsql
set search_path = ''
as $$
begin
  return old;
end;
$$;

-- Triggers fire in the order of their names, and these sort before every other one of their table:
-- the publication guard of decks sees the row kept, not the one proposed.
--
-- The roles are the API's: the database's owner can still clear a tombstone to repair data.
-- cards comes first, as a card's write goes on to update its deck.
create trigger cards_deleted_stays before update on public.cards
  for each row
  when (old.deleted_at is not null and new.deleted_at is null
    and current_user in ('authenticated', 'service_role', 'anon'))
  execute function private.keep_tombstone();
create trigger decks_deleted_stays before update on public.decks
  for each row
  when (old.deleted_at is not null and new.deleted_at is null
    and current_user in ('authenticated', 'service_role', 'anon'))
  execute function private.keep_tombstone();

reset lock_timeout;
