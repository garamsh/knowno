# ADR 0282: Schedule with FSRS-7 beside FSRS-6, and date a card by the model in force at its last review

> Status: accepted; its "Know" next shown on the next day at the earliest superseded by ADR-0329
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided to schedule with FSRS-7, in the first version released to the stores.
- [`docs/research/fsrs-7.md`](../../research/fsrs-7.md) §7 recommended waiting for a release, a choice of due-time policy and a rollout path:
  - fsrs-rs 7.0.0 (tag `v7.0.0`, commit `47b8a16fd7c670ba25c5a06dfd46609d8d212046`, 2026-11-10; crates.io `fsrs` 7.0.0) is the release. Its `src/model_v7.rs` and `src/inference_v7.rs` are those of the commit the report read: the formulas, the 34 default parameters and the state are unchanged.
  - The owner's due-time policy: a card answered "Know" is next due on the next day at the earliest.
  - The rollout path has to let an account move to FSRS-7, and back, without an app release.
- The app and the web compute with the one engine, and a card's reviews are kept for good, so any state can be computed again from them.
- An account that changes model has cards already dated by the other one. In a simulation of a user with 3,000 cards and 40 new ones a day, dating every card again on the day the account returned to FSRS-6 made 1,037 reviews due that day, against 160 to 242 on the three days before and after it; keeping each date until the card's next review left the day at 155.

## Decision

- **FSRS-7.** The engine computes FSRS-7 as fsrs-rs 7.0.0 does, with its default parameters, desired retention 0.9, its interval solver and its state: a slow and a fast stability and a difficulty. It computes in binary64. FSRS-6 stays as it is.
- **Whole days.** The solved interval is rounded to whole days, from 1 to 36500, and fuzzed as [ADR 0012](0012-fuzz-review-intervals.md) fuzzes FSRS-6's. The time between two reviews counts by the second.
- **One function of the reviews.** `schedule` takes all of a card's reviews, each with its fuzz factor, and the models its account ran with the time each came into force. An account runs FSRS-7 before its first change and without one.
  - The memory is the latest model's, over every review.
  - The due time is the one given by the model in force at the last review.
- This supersedes ADR 0003's choice of FSRS-6 as the engine's one model.

## Consequences

- Turning FSRS-7 on or off moves no due time: a card is dated by the new model from its next review on.
- An account returned to FSRS-6 holds the memories it would hold had it never left, since they are computed from the same reviews.
- Two devices holding the same reviews and changes compute the same schedule, so neither has to receive it from the other.
- A caller keeps the account's changes, not only its present model.
- Every answer replays the card's history. A review costs microseconds, and a card has tens of them.
- Reference values match within a tolerance and not exactly, since fsrs-rs computes in binary32. An interval within it of a half day may round to the other day.
- FSRS-7's intervals under a day are not used, so a card the model would show again the same day waits for the next.

## Signs the decision was wrong

- Users answer "Don't know" on the next day markedly more often for cards whose interval was raised to a day.
- A later fsrs-rs release changes the formulas or the default parameters, so the engine's FSRS-7 is no longer the published one.
- Histories grow long enough that replaying one on each answer is felt.
- Two clients show one card with different due times after both hold the same reviews.
