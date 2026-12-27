# ADR 0292: Show a missed card again the same day once its recall falls to 85%

> Status: accepted; its card known next shown on a later day superseded by ADR-0329
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A missed card comes back after 3 to 5 other cards ([ADR 0009](0009-multi-deck-session-and-random-queue-order.md)), whatever it is and however fast the user answers: seconds for one user, over a minute for another.
- FSRS-7 counts time by the second ([ADR 0282](0282-schedule-with-fsrs-7-beside-fsrs-6-and-date-a-card-by-the-model-in-force-at-its-last-review.md)), so it tells a card missed on its first day, forgotten within seconds, from one missed after weeks, which holds for minutes.
- Ways to time the re-show were compared in a simulation of 180 days at 20 minutes a day, over 96 conditions of six memory models and eight synthetic users, by the cards remembered per minute:
  - at a predicted recall of 85%, 0.9% ± 0.2 more than after 3 to 5 cards, clearly better in 19 conditions and clearly worse in 4;
  - at a fixed 30 or 60 seconds, 1% and 2% less;
  - with every card of the day scheduled by the model within it, 10% to 18% less.
- FSRS-7's benchmark does not tell gaps of seconds from gaps of minutes apart, and studies of people find a larger gain from gaps of minutes than it predicts. No user's records were read, so the gain in use is not known.
- One more showing the same day, an hour after a card missed on its first day is known, was compared too and is not taken: that card's recall rises, and the cards remembered per minute stay the same.

## Decision

- **Its time.** Under FSRS-7, a missed card's time comes when its recall, predicted from its memory with the miss counted, falls to 0.85 (`RESHOW_RECALL`): that long after the answer, in seconds, never rounded to a day. The engine's `reshow_at` computes it. It is computed once for each miss, and again only when the user changes one of the card's answers.
- **What is shown.** Whenever a card is chosen, a missed card whose time has come and after which at least three others were answered (`reshowOthersMin`) comes before the due and the new cards ([ADR 0290](0290-show-the-cards-due-before-the-new-ones-and-a-missed-card-before-both.md)); of several, the one missed earliest. With no other card left, the one missed earliest comes at once, whatever its time and the cards since.
- **A session opened again** keeps each time, computed from the stored memory, and counts the three others from its start.
- **A clock set back** does not hold a card: one missed at a time still to come counts as having reached its time, and a card's wait counts from the clock at its miss.
- **FSRS-6** counts whole days and gives no such time, so an account on it keeps ADR 0009's gap of 3 to 5 cards.
- **A card known** is still next due on a later day.
- **Both clients** are held to `supabase/fixtures/study-day/reshow.json`: scripted sessions with the card on screen after each answer, computed apart from the engine.
- This supersedes, under FSRS-7, ADR 0009's gap of 3 to 5 cards.

## Consequences

- A card missed on its first day waits seconds, so it mostly comes back after three others; one learned before waits minutes, and may come back among the new cards.
- The gap is no longer random under FSRS-7: a card may come back after the same three others twice.
- The web's session needs each card's memory, which the study page now sends.

## Signs the decision was wrong

- Cards missed under this rule are remembered no better the next day than under a gap of 3 to 5 cards.
