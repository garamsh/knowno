# ADR 0372: Keep one exam a user and count its days from the cards of the chosen notes alike on both clients

> Status: accepted; its opening to every account on 2027-01-11 superseded by ADR-0386
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The day's goal is set from the user's own amount ([ADR 0366](0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md)) and knows of no date the cards must be learned by.
- Exam mode is a paid feature: the user gives a date and notes, and the days until it are counted for those notes.

## Decision

- **One exam a user: a date and 1 to 200 notes.** No name. Turning it off stores no date and no note. Answers and due dates are the same with it on or off.
- **`public.save_exam` alone writes `public.exams`, one row a user, the later edit winning.** It takes the caller's own notes, and a date from the study day the edit was made in to two years and two days later. Turning it on takes a plan above Free and an open mode; turning it off takes the open mode alone.
- **The server says when exam mode is open**, through `public.exam_mode_open()`: from 2027-01-11 00:00 in Korea to every account, and before then to the accounts `private.exam_mode_early` names.
- **Both clients count a day alike**, on `supabase/fixtures/study-day/exam.json`:
  - the study days left, the exam's own left out, with the last of them kept for reviews: 1 fewer than the days left below 10, otherwise a fifth of them, from 3 to 28;
  - the new cards spread over the days before those;
  - a longest day of twice the user's usual time, from 20 to 60 minutes, or the usual time where it is longer; 20 minutes before 7 study days;
  - the answers still needed, from a table of answers a card takes by the days left, and a fitted count for a started card: `1 + 1.1 * log2(1 + left / (interval + 5))`, `left` the days from its due day to the exam;
  - a day of the longest length at least, and of 1.5 times the need where that is more, unless the need is past the longest day; due cards past it spread over up to 5 days, a day's newly due ones never held back; on the exam's day the due cards alone.
- **The figures of the table and the fit come from a simulation with the engine** (`web/src/features/study/__tests__/exam-simulation.test.ts`), which holds the estimate within 15% of it for new, half-learned and overdue cards.
- **The phone keeps the row in its database and syncs it**, with the server's word on the opening and the plan it last heard of. A change the server refuses gives way to the server's row.

## Consequences

- Nothing reads the exam into the day's goal, the card order or a screen yet.
- A card's newly due reviews are not capped, so a day short of time asks for more than the longest day it states.
- A build with no exam code ignores the table.

## Alternatives considered

- **A goal counted on the server.** The phone studies offline, and counts its goal there.
- **Several exams, or a named one.** The goal is one number a day.
- **A limit on a day's reviews.** A card due and not answered is forgotten further before the exam.
