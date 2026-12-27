# ADR 0317: Count the people who use a public note each hour, and show the number from ten

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner chose a list of public notes that shows how many people use each. A number under ten is not to be shown, nor to be guessed from the order.
- `decks.copy_count` counts who ever copied a note, not who still has it.
- A deck's row is synced: a write to it raises its revision, and every device that holds the deck pulls it again.
- Rejected:
  - Counting when the list is read. It would read the copied cards of every listed note.
  - A column on `decks`, for the revision it would raise.
  - A count kept by triggers on `cards`. Every sync push of a copied card would pay for it.
  - Telling clients "under ten". An order by use would still rank those notes.
  - Naming the service's own account by its display name, which is text a person writes.

## Decision

- A person uses a note when they copied it, are not its owner, and hold a live card of it. `private.count_deck_users()` counts them once an hour into `public.deck_user_counts`, which holds rows from ten up alone.
- `list_public_decks` answers the number, and takes the sort `used`: by the number from ten up, and every other note newest first after them.
- It also answers the note's subject, icon, colour and photo, and whether its owner is the service's own account. `decks.subject` is one of six keywords or null. `profiles.official` is written by the server alone.

## Consequences

- The number is up to an hour old.
- An app installed before this publishes with no subject, and its pushes leave a subject as it is.
- `copy_count` and the sort `copied` stay while an installed app reads them.

## Signs the decision was wrong

- The hourly count takes long enough to hold up other work.
- People ask why a note they just copied shows no change.
