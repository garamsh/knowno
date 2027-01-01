# ADR 0381: Count a day's goal from the picked study time once it opens

> Status: accepted; its opening on 2027-01-11 and the counting after that day with no pick superseded by ADR-0386
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The goal of [ADR 0366](0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md) and [ADR 0371](0371-add-a-share-of-new-cards-to-the-day-s-goal-of-reviews-and-study-it-before-the-rest-of-a-backlog.md) follows what the user has done, so a user cannot say how long a day is to take.
- [ADR 0377](0377-keep-the-daily-study-time-a-user-picks-in-its-own-table-apart-from-the-study-settings-older-builds-write.md) keeps a picked time that nothing read.

## Decision

With no exam on, and once exam mode is open to the account ([ADR 0372](0372-keep-one-exam-a-user-and-count-its-days-from-the-cards-of-the-chosen-notes-alike-on-both-clients.md)), in place of the goal of ADR 0366 and ADR 0371:

- **The time is the picked one, ten minutes where none was picked.** `study_settings.daily_minutes` is not read.
- **Every review due is in the goal up to a limit:** those of twice the time, of two hours more, or of a day, whichever is least, at the user's pace. Past it the goal holds what keeps the reviews waiting from growing, a fourteenth of twice the week's and the overdue, no fewer than the time holds and no more than the limit.
- **New cards fill the time the reviews due leave**, with no fixed share and no least.
- **The goal stored with the day's first answer stands**, so a time changed before it counts today and one changed after it counts from tomorrow.
- **The days ahead count each day the same way.**
- **A change of the time is proposed, never made.** Longer by ten minutes where 5 of the last 7 studied days answered one and a half times their goal, or, after more than 7, the reviews pass the limit; shorter by ten where 7 of the last 14 missed their goal. Shorter wins, and only days after the pick count, or after 2027-01-11 with none.

## Consequences

- A user it is not open to keeps the goal of ADR 0366 and ADR 0371. From 2027-01-11 it is open to everyone, and the parts of that goal nothing else reads can be removed.
- A day with more reviews than the time holds is longer than the time, which the clients are told so they can say it.
- One new card that takes longer than the whole time is never started by the time alone.

## Alternatives considered

- **A share of new cards beside the reviews, as ADR 0371 has.** The goal would then take longer than the picked time on a day whose reviews already fill it.
- **A hard limit at the time itself.** A user a little behind would have reviews left over every day.
- **Changing the time for the user.** A user who picks a time expects that time.
