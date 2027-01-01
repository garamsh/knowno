# ADR 0376: Start only the new cards an exam short of time has room for, and hold its days to the size said as it was saved

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Under [ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md) an exam short of time shared out every new card, and what a day holds was twice the usual time as of that day.
- In the simulation a day then ran at two to three times the size the plan states: started cards' reviews are never held back, and the usual time grew as the exam's days were studied.

## Decision

- **Short of time, only the new cards there is room for are started**: the answers of the days left, less those the started cards take before the exam, over the answers a new card takes.
- **The cards the plan says are seen are the started ones and those there is room for in 0.88 of the answers of the days left.** The day's new cards are counted over the whole of them, each day again, and shared over the days before the review-only ones.
- **Short of time, a day holds the size the study days before the exam was saved give**, and a day is short where its need is past that size. A day that is not short is counted as before.

This supersedes, in ADR 0372, that the new cards are spread over those days whatever the time, and that a day short of time holds the longest day of that day's usual time.

## Consequences

- A client counts a day from two windows of study days: the one before today and the one before the exam was saved.
- The first days of an exam short of time hold fewer cards than the size stated, since the reviews of what they start come later.
- Days left unstudied are not made up, so the cards seen fall below the number the plan said.
- Saving the exam again reads the usual time afresh.

## Alternatives considered

- **Another figure than 0.88 alone.** With the usual time still growing, no figure held a day to the size stated.
- **A limit on a day's reviews.** A card due and not answered is forgotten further before the exam.
- **The size stored with the exam.** The study days before it was saved already give it.
