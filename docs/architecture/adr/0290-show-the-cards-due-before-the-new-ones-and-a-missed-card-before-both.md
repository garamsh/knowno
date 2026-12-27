# ADR 0290: Show the cards due before the new ones, and a missed card before both

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0009](0009-multi-deck-session-and-random-queue-order.md) shuffles the due and the new cards together, so a user who stops partway leaves reviews behind while new cards were shown. A review left is a card being forgotten; a new card left has nothing to lose.
- ADR 0009 ruled out new cards after the due ones as a block, since new cards then always trail. That is now what is wanted: the day's minutes go first to what is about to be forgotten, and the new cards take the room left.

## Decision

- **Order.** Whenever a card is chosen, a session shows the first there is of:
  1. a card missed in it whose gap has passed;
  2. a card due;
  3. a new card, oldest first, up to the day's new cards.
- **The gap** stays ADR 0009's: 3 to 5 other cards, or as many as remain. A missed card comes back after it among the due and the new cards alike.
- **The due cards' own order** stays: shuffled, and in a backlog the earliest due first in shuffled runs of ten ([ADR 0025](0025-order-a-review-backlog-by-due-date-and-pause-new-cards.md)).
- **A session opened again** follows the same order from what is left: the due cards not answered, then the new ones, with each card still missed put back after its gap.
- **Both clients.** `orderQueue` in `queue.dart` and `queue.ts` holds the rule, and `supabase/fixtures/study-day/plan.json` the order of each of its days when every random draw is 0.
- This supersedes ADR 0009's new cards at random places among the due ones. Its shuffle of the due cards, its gap and its one random source stand.

## Consequences

- A user who stops once the due cards are done leaves only new cards.
- The new cards of a day come in the order they were made, which is the same each time a session is opened. Each is shown for the first time, so there is no sequence to have learned.
- The phone and the web draw from different random sources, so the due cards among themselves still come in different orders on the two.

## Signs the decision was wrong

- Users with many reviews stop before the new cards day after day and say they never learn anything new.
