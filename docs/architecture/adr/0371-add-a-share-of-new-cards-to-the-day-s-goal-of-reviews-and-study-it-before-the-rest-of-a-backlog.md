# ADR 0371: Add a share of new cards to the day's goal of reviews, and study it before the rest of a backlog

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0366](0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md) fills the goal with the day's reviews, and with new cards only up to its least.
- Where reviews wait, the goal is then reviews alone, and a session shows every due card before the first new one, so a user with new cards left hardly starts any.
- Rejected:
  - **New cards in the place of some of the goal's reviews.** The goal's reviews are what keeps the reviews waiting from growing.
  - **New cards among the reviews.** The order within the goal stays reviews first.

## Decision

- **The new share** stands beside the goal's reviews: a fifth of them, rounded up, at least 5 and at most 15; 5 where the day's reviews are past twice the usual; never more than the new cards left. With no study day to tell the usual, the goal's reviews are all of the day's and the day counts as not past it.
- **The user's own goal** is the goal's reviews and the new share, and stands where ADR 0366 has the user's own amount, the turn from the seventh day to the fourteenth included. The goal of the first six days, the least, never more than the cards there are, and a stored goal stay.
- **The order within the goal** is the reviews it still holds, then the new cards it still holds, then the other due cards, the other new cards and the cards studied ahead. It holds the goal's reviews less the reviewed cards answered in the day, and as many new cards as the goal has past its reviews less those started in the day. Over chosen notes the order is the same and the numbers are every note's.
- **The day as it started** gives the numbers: a card answered in the day that had an earlier answer is one of the day's reviews, as before, and is overdue or of the week by when it was due at the day's start, computed again from those answers; a card first answered in the day is neither.
- **"밀린 카드 다 봤어요!"** still comes once every due card is answered.
- **The days ahead** count each day's goal reviews and new share, and start those new cards, which then come back.
- **Supersessions.** This replaces, in ADR 0366, the user's own goal being its reviews with new cards up to the least alone, every due card coming before the first new one, and the days ahead holding no new card.

## Consequences

- A user with new cards left starts some every day they reach their goal.
- A goal is larger by the share, and the reviews waiting fall more slowly for a user who studies no further than it.
- A card studied ahead of its due day is not among the day's reviews.
- A client reads the day's answered cards' earlier answers to tell the day's goal.

## Signs the decision was wrong

- Users stop reaching the goal where they reached it before the share.
- The reviews waiting go on growing for users who reach their goal every day.
- A session opened again in a day orders its cards unlike the one before.
