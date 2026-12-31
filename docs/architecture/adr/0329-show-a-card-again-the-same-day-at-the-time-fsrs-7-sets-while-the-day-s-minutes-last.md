# ADR 0329: Show a card again the same day at the time FSRS-7 sets while the day's minutes last

> Status: accepted; its end of a known card's showings with the day's minutes, and its known card past the day's plan not shown again, superseded by ADR-0366
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A card answered "Know" is next due on a later day ([ADR 0282](0282-schedule-with-fsrs-7-beside-fsrs-6-and-date-a-card-by-the-model-in-force-at-its-last-review.md), [ADR 0292](0292-show-a-missed-card-again-the-same-day-once-its-recall-falls-to-85-percent.md)), though FSRS-7 sets some cards a time minutes or hours after it.
- The owner decided that while the day's study minutes last, a card comes back at the time the model sets, whatever its answer; and that once they are used up, only the cards still not known do.
- Studies of people, read in their abstracts:
  - of words recalled once, those tested again were remembered far better later than those only studied again (Karpicke and Roediger, 2008, doi:10.1126/science.1152408);
  - over three experiments, the authors advise recalling an item correctly three times when it is first learned, then relearning it three times at wide intervals; more recalls at first mattered less as relearning grew (Rawson and Dunlosky, 2011, doi:10.1037/a0023956).
- The simulation ADR 0292 gives, of synthetic users, found fewer cards remembered per minute with every card scheduled within the day. The owner does not take synthetic users as evidence of what helps people, so it does not decide this.
- With FSRS-7's default parameters, a new card known at first is next shown after 4.8 days. One missed, then known a minute later, comes after 27 minutes, then 4.3 hours, then 23.8 hours, when it is known each time. One missed twice first comes after 3 minutes, then 8, then 22. So the cards shown again are almost all cards missed that day.

## Decision

- **A known card's time.** Under FSRS-7, a card answered "Know" is shown again the same day when its recall falls to the desired retention, 0.9, if that second is before the study day ends. The engine's `repeat_at` computes it, and a missed card's time at 0.85 as before, from the card's answers alone; neither is rounded to a day.
- **While the day's minutes last**, a card whose time has come and after which three others were answered comes before the due and the new cards: a missed one first, then a known one, the earliest due first.
- **Once they are used up**, only the cards without a "Know" that day are shown again, until they have one. The day's cards not yet shown are not cut.
- **The time used** is the time of the day's answers over every deck, each up to 30 seconds (`answerCapMs`), as the pace counts them. Answers to cards past the day's plan are left out.
- **With nothing else to show**, a known card due within 30 minutes (`earlyRepeatMax`) comes at once, the earliest due first, and once a day for each card. Whether it already did is read from its answers: one was given before the time an earlier "Know" of that day set. A card due later waits for the app to be opened again.
- **A card is done** for the day once it has a "Know" in it, whatever its answers after. So a card shown again moves neither the day's cards nor those done, and a day once finished stays finished.
- **The stored due time stays** whole days, at least one, so a card not shown again that day is due the next, and nothing synced changes.
- **A card studied past the day's plan** is not shown again once known. **FSRS-6** counts whole days, so an account on it is as before.
- **Both clients** are held to `supabase/fixtures/study-day/reshow.json`, whose sessions are computed apart from the engine.
- This supersedes ADR 0282's "a card answered 'Know' is next due on the next day at the earliest", for the showing and not the stored time; ADR 0292's "a card known is still next due on a later day"; and ADR 0061's `Done` by the day's latest review.

## Consequences

- The next card follows from the stored answers and the time, so closing the app or changing device does not move it. The three others are still counted from the session's start.
- A user of a few cards ends the session rather than going round them until the minutes are used up.
- A day takes more answers than the pace of days before this rule tells, until its expected time counts them.
- A session reads every answer to the cards answered that day, not only their stored memories.

## Signs the decision was wrong

- The share of cards answered "Know" at their first answer of the next day does not rise for cards missed the day before.
- The time a day takes runs past its minutes more often than before.
