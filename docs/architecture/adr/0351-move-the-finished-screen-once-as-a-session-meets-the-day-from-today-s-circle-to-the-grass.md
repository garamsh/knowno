# ADR 0351: Move the finished screen once as a session meets the day, from today's circle to the grass

> Status: superseded by [ADR 0378](0378-leave-a-session-at-once-with-no-finished-screen-and-show-the-place-gone-back-to-only-with-the-answers-given.md)
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The screen a session ends on ([ADR 0343](0343-tell-on-home-s-own-sky-what-a-session-finished-the-day-its-note-or-cards-past-the-day.md)) shows the day met, the streak and the grass ([ADR 0342](0342-grow-grass-on-home-s-ground-by-the-days-a-goal-was-met-each-plant-kept-to-what-it-was-drawn-by.md)) as they end. What the session changed cannot be told from what stood before it.
- The owner chose what moves, in what order and for how long.
- Rejected:
  - Stepping the grass through its own rule for a growth between two days. A plant that comes in between would jump to 10 high in the middle of the movement.
  - Moving the mascot. It has its breath and its blink, and a second movement beside the grass divides the eye.
  - Playing it wherever the screen opens on a day met. The movement would tell of a change the session did not make.

## Decision

- It plays where the session's own answers met the day, once. Everywhere else the screen stands as it ends.
- From 0 to 0.5 s today's circle fills, from as far as the day was done when the session opened.
- From 0.5 to 0.7 s the check comes over it, with the new count.
- From 0.7 to 1.5 s the grass grows from the day before's to today's: each plant from its size then, a new one from nothing, and the ground from its shades then. A grass that was full does not move.
- Then the lines under the days fade in over 0.2 s. They keep their room from the start, so nothing else moves for them.
- "완료" works from the start. A screen reader reads everything as it ends.
- Under reduce motion everything is drawn as it ends, at once.
- Leaving the screen stops it, and coming back finds the screen as it ends.

## Consequences

- The lines about tomorrow come 1.5 s after the screen, on a day met.
- Every plant is drawn again at every frame of the 0.8 s.
- The times are written in both clients, in `finish_view.dart` and `globals.css`.

## Signs the decision was wrong

- The movement drops frames on an older phone.
- Users leave before the lines show, and ask where tomorrow's cards are told.
