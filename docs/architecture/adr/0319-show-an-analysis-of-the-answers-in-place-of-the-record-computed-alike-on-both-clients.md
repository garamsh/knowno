# ADR 0319: Show an analysis of the answers in place of the record, computed alike on both clients

> Status: accepted; superseded in part by [ADR 0357](0357-count-the-cards-of-each-day-ahead-as-that-day-will-take-them-each-day-before-it-finished.md) where it says what the days ahead count
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The 기록 tab showed the retention over a period, three recall bands, the cards mastered at the end of each of eight weeks and twelve weeks of study days ([ADR 0037](0037-define-the-record-tab-s-retention-recall-bands-mastered-weeks-and-study-days-and-compute-them-on-the-device.md), [ADR 0151](0151-draw-the-previous-study-card-as-one-centred-scrolling-column-on-a-grade-line-put-the-mascot-between-the-cards-finish-on-a-hero-panel-and-redraw-the-record.md)). It measured the study and did not say what to do next.
- The owner asked for a screen that names what the user often gets wrong and how the study goes on, from the answers already stored, with nothing new collected or sent and no model asked.
- The web reads a card's answers from the server and computes there ([ADR 0047](0047-read-the-web-record-through-two-server-functions-and-fold-it-through-the-engine-on-the-server.md), [ADR 0287](0287-compute-a-card-s-memory-on-the-web-s-server-from-its-answers-and-bring-behind-memories-up-to-date-before-a-page-reads-them.md)), and neither function it used carries an answer's time.

## Decision

- **Name.** The tab, the menu entry, the screen and its spoken labels are "분석". The web keeps `/record`.
- **A scheduled review** stays a card's first answer of a study day after an earlier day's answer (ADR 0037).
- **Figures, on both clients.**
  - A stuck note has at least 30 scheduled reviews in the last 30 study days and under 90% of them known. The three lowest are shown.
  - A card often missed was not known on a scheduled review on three study days or more.
  - The cards remembered now are the sum of the reviewed cards' probabilities of recall, rounded, beside how many are mastered, learning and new.
  - The cards about to be forgotten are the reviewed ones below 0.8, shown only when there is one.
  - The days ahead are the reviewed cards due on each of the next seven study days. A card already overdue is in none of them.
  - The study days are the days with an answer, each with its distinct cards and its time, an answer counting 30 seconds at most. A week starts on Monday.
  - A deleted card's answers count toward the study days, the time and the streaks, and toward nothing about a note or a card.
- **One line of suggestion** names the note most often missed, or a day ahead holding at least 1.5 times the average and more than ten cards over it, or both. With neither, it is left out.
- **Too little to judge.** While no note has 30 scheduled reviews in the window, a panel saying so takes the place of the suggestion and the stuck notes. In the first seven study days the study days are one week. With no answer at all the screen says so and offers to study.
- **Removed.** The retention line and its period control, the recall bands and the weekly mastered bars go, with their code and tests.
- **The web's read.** `public.study_analysis_answers()` returns, for every card of the caller's with an answer, live or deleted, its ratings, times, fuzz factors and durations, oldest first. The web computes the figures on the server from it.
- **One fixture.** Both clients' calculations are tested on `supabase/fixtures/study-day/analysis.json`.
- **Heat tokens.** `heat0`–`heat3` are `#E9EEFB`, `#C3D1FB`, `#7F9BEF`, `#2547D0` in light and `#2C3859`, `#3E5490`, `#5F82CF`, `#8AB4FF` in dark, the drawing the owner settled. Adjacent steps differ in lightness by at least 1.3:1.
- **Layout.** One column on the phone and the narrow web. From 1024 px the web puts the suggestion across both columns, the stuck notes, missed cards and remembered cards on the left, the days ahead and study days on the right, each panel at its own height.
- **Supersedes** ADR 0037's retention, recall bands, mastered weeks and 84-day study days, and ADR 0151's redraw of 기록 and its heat values and 1.5:1 between them.

## Consequences

- The screen says where to study next, and a note or a card shows there only once there is enough to say it from.
- A user loses the retention trend and the weekly mastered count.
- The light heat steps are closer than before, so the two lightest days are harder to tell apart.
- `study_record_cards` and `study_record_memories` stay for web builds from before this one.

## Signs the decision was wrong

- Users ask where the retention or the weekly count went.
- Most users see the too-little-to-judge panel for weeks, so 30 reviews is too high.
- People report that they cannot tell the light heat steps apart.
- The screen is slow to open on a large library.
