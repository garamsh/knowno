# ADR 0335: Count the time a card takes in a day from the user's miss rate and the day's repeats

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0283](0283-fill-each-day-s-new-cards-by-the-time-a-card-takes-in-a-day-with-the-reviews-averaged-over-two-weeks.md) takes a card's time in a day from the time cards took on the days before. [ADR 0329](0329-show-a-card-again-the-same-day-at-the-time-fsrs-7-sets-while-the-day-s-minutes-last.md) shows a card again the same day after it is known, so those days tell less than a day takes from now on, for as long as they are in the window.
- The owner decided that the time takes the repeats into account, from the user's own rate of misses and time.
- With FSRS-7's default parameters, a new card missed, then known a minute later, is shown again after 27 minutes, and known then, after 4.3 hours. A review card missed and then known is shown again after 112 minutes or more (ADR 0329's figures, and the engine's for a review).
- ADR 0283's 12 s and 16 s for a user with few answers came from a simulation of synthetic users, which the owner does not take as evidence.

## Decision

- **A card's time is its expected answers at the user's time an answer.** For a review card, L × (1 + m / 0.85). For a new card on its first day, F + L × m × (1 / 0.85 + 1 + 0.1 / 0.85).
  - F is the time of a card's first answer, and L of any other, each answer up to 30 s, as the day's time used is counted.
  - m is the kind's share of cards missed: of the new, at their first answer; of the reviews, at their first answer of a day.
  - A missed card is shown at a recall of 0.85 until it is known, 1 / 0.85 answers.
  - A new card missed first comes once more after it is known, at a recall of 0.9, and until it is known again when missed then. Under FSRS-6 it does not, and that part is left out.
- **The user's own, from the first answer on.** Each of the four is the mean over the window of ADR 0043, weighted as there, with the default counted as 20 answers more. So it starts at the default, is half the user's own at 20, and nearly all at 1,000, with no jump.
- **The defaults**, until then:
  - 10 s an answer, first or later, which ADR 0085 set.
  - 10% of the review cards missed: they come at a desired retention of 0.9.
  - 24% of the new cards missed: the share of "Again" in `first_rating_prob`, the default of the simulator in `fsrs` 7.0.0, BSD-3-Clause, which this app schedules with. The crate does not say whose answers it comes from, and its users' cards may differ from ours, so it is a start and no more.
- **The day's cards** follow ADR 0283's limits and ADR 0289's, at these times. The reviews of the 13 days before count by their number at the review time, not by the time they took, so the average holds the repeats from the first day. ADR 0085's figure stays among the limits as it was.
- **It stands for the day.** It reads the answers before the day alone. The minutes left shown while studying are those of the cards left.
- **Tomorrow's cards and minutes** are counted by the same rules, with today's answers as the last day of the window, the reviews due before tomorrow ends, and the cards not yet started.
- **On the server**, `study_days_before` also returns each study day's new cards missed at their first answer and review cards missed at their first of the day. Its arguments and earlier columns are unchanged. A client that finds no such column counts the default misses, so the clients and the server can be deployed in either order.
- **One result on every client**, held to `supabase/fixtures/study-day/plan.json`, computed apart from both.
- **Alternatives considered:**
  - The time cards took, as before, until the days under the new rule fill the window. It reads short for weeks.
  - That time times a fixed factor for the repeats. It is wrong for a user who misses few cards or many.
  - Counting each card's own next times through the engine. The figure would need the memory model for every card on every count, for the few cards whose repeats differ.
  - The public answers of Anki users, `anki-revlogs-10k`, for the defaults. Its licence allows memory research alone, and other uses on request.
- This supersedes ADR 0283's time of a card, its defaults of 12 s and 16 s, and the time of past review cards in its average.

## Consequences

- A first day at the default 20 minutes takes 19 new cards, where ADR 0283 took 18, and 20 under FSRS-6.
- A user who misses many new cards is given fewer of them, and one who misses few is given more.
- A day finished by a client counting by ADR 0283 can have a few cards left once the client counts by this rule, on the day of the change.
- The minutes left count a card missed today as a review card, so they leave out the one more showing of a new one, about an answer each.
- A known card left waiting when the session ends is not in the minutes left.

## Signs the decision was wrong

- The time a day takes differs from the time shown when it started by more for users with a full window than it did under ADR 0283.
- Users' own shares of misses, once known, lie far from 24% and 10%.
