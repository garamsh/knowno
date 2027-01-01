# ADR 0376: Count an exam's day from its notes, and start only the new cards it has room for

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Under [ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md) an exam short of time shared out every new card, and what a day holds was twice the usual time as of that day.
- [ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md) counts a day of an exam but leaves open what the day's goal, a session's order and the days ahead make of it.
- In the simulation a day then ran at two to three times the size the plan states: started cards' reviews are never held back, and the usual time grew as the exam's days were studied.

## Decision

- **Short of time, only the new cards there is room for are started**: the answers of the days left, less those the started cards take before the exam, over the answers a new card takes.
- **The cards the plan says are seen are the started ones and those there is room for in 0.88 of the answers of the days left.** The day's new cards are counted over the whole of them, each day again, and shared over the days before the review-only ones.
- **Short of time, a day holds the size the study days before the exam was saved give**, and a day is short where its need is past that size. A day that is not short is counted as before.

This supersedes, in ADR 0372, that the new cards are spread over those days whatever the time, and that a day short of time holds the longest day of that day's usual time.

While an exam is on, in place of the goal of [ADR 0366](0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md) and the order of [ADR 0371](0371-add-a-share-of-new-cards-to-the-day-s-goal-of-reviews-and-study-it-before-the-rest-of-a-backlog.md):

- **The day's goal is the exam's, over the cards of its notes alone**: its reviews and new cards, and its minutes. It is kept with the first answer as any goal is, and every note's answered card finishes it, so a day is met and a streak counted as before.
- **A session over every note takes** the notes' reviews the goal holds, their new cards it holds, their other reviews, the other notes' reviews, their other new cards, then the other notes' new cards, then the cards studied ahead. A session over notes the user chose keeps its own order.
- **On the last study day the cards due on the exam's day are due**; on the exam's day the due ones alone are the goal.
- **The days ahead before and on the exam's day hold its notes' cards alone.**
- **It is counted apart from the ordinary goal** (`exam_today.dart`, `exam-today.ts`), which runs unchanged wherever no exam is on.

## Consequences

- Other notes' reviews wait outside the goal until the exam is over, and come due in a pile after it.
- A client counts a day from two windows of study days: the one before today and the one before the exam was saved.
- The first days of an exam short of time hold fewer cards than the size stated, since the reviews of what they start come later.
- Days left unstudied are not made up, so the cards seen fall below the number the plan said.
- Saving the exam again reads the usual time afresh.

## Alternatives considered

- **Another figure than 0.88 alone.** With the usual time still growing, no figure held a day to the size stated.
- **A limit on a day's reviews.** A card due and not answered is forgotten further before the exam.
- **Every note's due cards in the goal.** The exam's new cards would not fit in the time.
- **One goal function with a branch for an exam.** The ordinary goal changes for reasons of its own.
- **The size stored with the exam.** The study days before it was saved already give it.
