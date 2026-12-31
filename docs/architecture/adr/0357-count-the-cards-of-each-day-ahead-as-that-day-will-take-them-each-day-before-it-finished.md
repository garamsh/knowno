# ADR 0357: Count the cards of each day ahead as that day will take them, each day before it finished

> Status: accepted; its days ahead taking what the minutes hold superseded by ADR-0366
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0319](0319-show-an-analysis-of-the-answers-in-place-of-the-record-computed-alike-on-both-clients.md) draws 앞으로 볼 카드 as the reviewed cards whose stored due time falls in each of the next seven study days. The study screen takes a day's cards by [ADR 0289](0289-take-as-many-reviews-as-the-day-s-minutes-hold-and-let-the-latest-due-wait.md) and [ADR 0335](0335-count-the-time-a-card-takes-in-a-day-from-the-user-s-miss-rate-and-the-day-s-repeats.md), so the two differ:
  - the cards overdue are in no day ahead, though the days take them;
  - the new cards each day starts are left out;
  - a card studied today or on a day ahead comes back within the week, and is counted on its first day alone;
  - a day with more due than its minutes hold is shown whole, though the day takes what it holds.
- Made-up users, each day studied to its end by the app's own sessions, held these cards tomorrow and on the six days after. Each figure is the mean of five runs with other answers and other cards.

| User | Shown by ADR 0319 | Held |
|---|---|---|
| many overdue | 51 11 8 6 4 3 3 | 56 35 44 28 23 20 20 |
| many new cards | 42 22 19 18 15 11 2 | 64 70 72 73 74 80 80 |
| few minutes a day | 14 8 4 6 5 3 2 | 19 20 17 19 20 19 21 |
| just started | 5 0 0 3 4 4 2 | 26 32 33 39 47 57 64 |
| every card started | 7 5 2 2 3 2 2 | 7 8 5 6 6 5 6 |

- 홈's "다음 복습", shown with nothing left today and no answer given today, counted every card due that day, past what the day takes.

## Decision

- **A day ahead is counted as today is.** The days are walked one by one from today's end. Each takes the reviews and new cards that the rules of ADR 0289 and ADR 0335 give it, over every note, from the days before it, the earliest due first. There is no second rule for a day's size.
- **What is assumed.** The figure is what the days hold if:
  - today and every day before the one shown is finished, and nothing past it is studied;
  - the user misses the share of new cards and of reviews they have missed until now, by ADR 0335's shares, defaults included, and takes the time an answer they have taken;
  - no card is added, changed or deleted, and the daily minutes and the model stay;
  - a day is studied from twelve hours after its start, for the daily minutes.
- **The misses are spread evenly.** Which cards will be missed is not known, so every so many cards one is missed, counted on over the days. The draw of a card's interval is spread evenly too, by its place in the count. The same input gives the same figure each time it is read and on every client.
- **The engine studies a day.** `study_ahead` gives each card's memory and due time after a day ahead, by the same schedule and the same repeats as a session's. The walk over the days is written in each client, as the rules of a day's size are, and `supabase/fixtures/study-day/ahead.json` holds both to one result.
- **홈's "다음 복습" counts no more than the day's reviews**, at today's pace. It names the first day a card falls due, as before.
- **The words do not change.** Nothing stored changes: no answer, no due date, and not today's count or order.
- **Alternatives considered:**
  - The stored due dates cut at a day's size. It leaves out the new cards and the cards that come back, the larger part of the gap for a user who starts cards.
  - The mean of many simulated weeks. It costs many times the work, and answers nothing more than one week with the misses spread.
  - Each card split into a part known and a part missed. The parts double with every answer.
  - Moving the rules of a day's size to the engine. It would leave one copy of them, but it moves today's count, which this change must leave as it is.
- This supersedes ADR 0319 where it says what the days ahead count.

## Consequences

- For the users above, tomorrow is counted to the card once today is finished, and each of the seven days within 3 cards and 15% of what it held. The last days of a user who has just started read lowest, 55 for 64.
- A user who skips a day, studies past a day or adds cards sees the days ahead change.
- The figure holds a card once for each day it is studied, so the seven days add up to more than the cards due.
- 분석's suggestion about a day with many cards reads these counts.
- With 5,000 cards on a desktop, the days took about 0.02 s to count in the app and 0.04 s in the web's code. With the app's reads of the stored answers, 0.3 s of the 0.5 s 분석 takes to read. Neither was measured on a phone.

## Signs the decision was wrong

- Users who finish every day meet counts further from the ones shown than the bounds above.
- The first day ahead differs from the count the next day opens with, for a user who finished today and changed no card.
