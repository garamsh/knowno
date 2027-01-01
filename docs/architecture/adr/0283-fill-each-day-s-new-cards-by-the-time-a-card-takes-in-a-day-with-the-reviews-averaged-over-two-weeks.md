# ADR 0283: Fill each day's new cards by the time a card takes in a day, with the reviews averaged over two weeks

> Status: accepted; its time of a card, the defaults of it and the time of past review cards superseded by ADR-0335; its number of new cards a day superseded by ADR-0366
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0085](0085-fill-each-day-s-new-cards-from-the-daily-study-minutes-the-user-sets-stored-per-user-on-the-server-and-synced.md) fills the daily minutes left after the due reviews with new cards, at the time of one answer. A "Don't know" card is answered again the same day, so a day of cards counted once each runs past the minutes. A light day of reviews is filled with new cards, whose reviews make later days heavy.
- The rules were compared in a simulation of 180 days at 20 minutes a day, over six synthetic users and six memory models, FSRS-6 and FSRS-7 among them. On average over the 36:

  | | ADR 0085 | This rule |
  |---|---|---|
  | A day's minutes | 29.1 | 20.1 |
  | Distance of a day from the minutes | 46% | 13% |
  | Change of the new cards from one day to the next | 53% | 17% |
  | New cards on the first day | 120 | 18 |

  The cards remembered per minute studied were the same. No user's records were read, so the size of the gain in use is not known.
- **Alternatives considered:**
  - **A time predicted for each card**, from its own earlier answers. It left the distance from the minutes where it was.
  - **A forecast of the reviews of the next 30 days.** Its days were 17% from the minutes, it needs the memory model, and it would run on both clients.
  - **ADR 0085's formula with the time of a card in place of an answer.** Its days were 10% from the minutes, but its new cards changed by 63% from one day to the next.
  - **Storing the day's new cards when the day starts.** The figure follows from the stored answers, card states and minutes, and answering does not move it, so a stored one would only add a value to sync and to reconcile between devices.
- [ADR 0025](0025-order-a-review-backlog-by-due-date-and-pause-new-cards.md) pauses new cards in a backlog, while more than three days of reviews are due. It was measured at a fixed 20 new cards a day, which left no other brake. A few cards passed at once under FSRS-7 fall due four to seven days later, and a single one due is then a backlog.
- The simulation was run with and without that pause under this rule, scheduling by FSRS-6 and by FSRS-7:
  - over the 36 conditions with daily study, nothing differed, and the pause held back no new card;
  - after 90 days of study and 7, 30 or 90 days away, nothing differed: the reviews due fill the day, so this rule takes no new card on the return day by itself, nor for as long as they do;
  - after 1 or 3 days of study and 7 away, the pause acted in one of the profiles alone, a user who finds the cards easy, under FSRS-7: on average it took 12 and 2 new cards on the return day in place of 18 and 20, on a day of 5 to 12 minutes against the 20 set. The cards remembered later were within 1%.
- The pause is also judged on the cards still due at the moment, so a backlog partly answered and reopened lets new cards in, and the day grows while the user studies.
- The states of deleted cards stay stored until they are purged, and both clients counted them among the due reviews, which took room from new cards.

## Decision

- **A card's time.** The time counted is one card's in one study day, every answer to it included: for a review card, one answered before the day, and for a new card on its first day. The window of 30 study days, the half-life of 7, the cap of 30 s an answer and the least of 20 are [ADR 0043](0043-set-each-day-s-new-cards-from-the-user-s-recency-weighted-study-time-and-pace-and-count-an-answer-s-time-only-in-the-foreground.md)'s; the 20 now counts cards. With fewer, a review card is taken at 12 s and a new card at 16 s. The minutes the clients already show use the same times.
- **New cards.** With M the daily minutes, D the reviews due as the day stood when it started, r a review card's time and n a new card's, a day's new cards are the fewest of these, rounded down and never below zero:
  - (M − the mean time of review cards a day) / n, the mean over the 14 study days that end with today, today's taken as D × r;
  - (1.15 × M − D × r) / n;
  - M / (n + 4 × r), since a new card a day brings about four reviews a day later;
  - ADR 0085's figure, (M − D × its review pace) / its first-answer pace.
- **The day's cards** are the reviews due and the new cards, each counted once however often it is shown.
- **The figure is the day's from its start.** It is read from the answers before today, D and M, and D counts a card answered today as it stood before, so studying does not move it. Within a day:
  - another device counts the same once both have synced;
  - a note added while the deck held fewer new cards than the figure brings the day up to it, and never past it;
  - a deleted card leaves D unless it was answered today, so deleting due cards makes room for new ones;
  - a change of M applies at once, as under ADR 0085; new cards already started past a lower figure are counted apart ([ADR 0087](0087-count-the-cards-studied-past-the-day-s-plan-apart-so-they-never-reopen-the-day-or-grow-its-goal.md)).
- **The first day of this rule.** ADR 0085's figure stays among the limits, so a day a client finished by it is still finished once the client counts by this rule. In the simulation this limit moved the mean day by at most 0.1 minutes. It can go in a later release, once no client counts by ADR 0085.
- **No pause in a backlog.** The day's new cards are taken whether or not its reviews are a backlog, since the minutes already hold them back. ADR 0025's threshold and its order stay: in a backlog the due cards come earliest due first in shuffled runs of ten, and the new cards after them. 홈 says "새 카드는 잠시 쉬어요" where a backlog leaves no new card to take, and shows the day's count otherwise; the daily minutes' preview shows its two tiles always.
- **No memory model is read**, only answers and due times, so the rule is the same under FSRS-6 and FSRS-7.
- **One result on every client.** Each figure is computed in whole milliseconds. `supabase/fixtures/study-day/plan.json` holds answers with the days, the paces and the cards they give, and the tests of the phone, the web and the server read it.
- **On the server**, `study_days_before` also returns each study day's review cards and their time. Its arguments and the columns it returned are unchanged, so a web app from before reads it as it did.
- **Supersession.** This supersedes ADR 0085's rule for a day's new cards and its 10 s an answer as the pace of a user with few answers. The setting, its bounds, its storage and its sync stand. It also supersedes ADR 0025's pause of new cards in a backlog and the sentence for it.

## Consequences

- A new user's first day takes 18 new cards at the default 20 minutes, and the first two weeks are shorter than the minutes, since the reviews of those cards have not come yet. "이어서 하기" is the way to study more.
- After days away every due card is still taken at once, so that day runs past the minutes.
- A user back within days of starting takes new cards again on the first day back.
- An answer from an earlier day that syncs late can move today's figure, as it could before.
- A phone and a web app of different versions can show different figures for the same day until both count by this rule.

## Signs the decision was wrong

- Days measured in use run well past or well short of the minutes.
- New users stop in the first two weeks because the day ends too soon.
