# ADR 0382: Keep a deck or card deleted when a client writes it live again

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A tombstone wins over a live row in the app's merge (`app/lib/sync/src/merge.dart`), whichever was written later.
- The server held no such rule: it stored the row a write sent, and a sync run pushes whole rows.
- No client clears `deleted_at` on purpose: nothing in `app/`, `web/` or `supabase/` restores a deleted deck or card.
- Released builds of the app upsert without reading the rows back, and stop a run on a refused request.

## Decision

A `before update` trigger on `decks` and `cards` leaves the row as it was when a write by `anon`, `authenticated` or `service_role` would set a non-null `deleted_at` to null.

- **The write is no error.** The other rows of its request are stored.
- **The row takes a new revision**, so the writer's next pull returns the tombstone.
- **The database's owner is not held**, so data can still be repaired.
- Between two tombstones, and between two live rows, the write is stored as before.

## Consequences

- An edit made to a deck or card while it was being deleted elsewhere is dropped, as the app's merge drops it.
- A feature that restores a deleted deck or card needs a function that runs as the owner, or a new decision.
- A row the purge has deleted is inserted as new by a write that still holds it live. This rule does not cover that.

## Alternatives considered

- **Refuse the request.** One deleted row would fail every row sent with it, and the run would send them again.
- **Skip the row, returning null.** The row would keep its revision, and a device whose cursor had passed it would never take the tombstone.
- **Keep `deleted_at` and store the rest.** It would write content onto a tombstone, among them one the purge had stripped.
- **A `where` on the upsert.** PostgREST's upsert takes none, and released builds would not send it.
