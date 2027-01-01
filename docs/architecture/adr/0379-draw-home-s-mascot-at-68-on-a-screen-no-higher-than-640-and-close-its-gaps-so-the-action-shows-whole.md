# ADR 0379: Draw 홈's mascot at 68 on a screen no higher than 640, and close its gaps, so the action shows whole

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0193](0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md) draws 홈's mascot at 140 in every state and on every screen, and 홈 as one screen with no scroll.
- On a screen 568 high, such as a 320 by 568 phone's, the two do not both hold: the action reaches under the tab bar.

## Decision

- **On a screen no higher than 640, 홈's mascot is 68**, on both clients, with 18 over the sky's words. Every higher screen keeps 140.
- **Both clients close their other gaps there too**: the sky's top, its words' lines and the ground's spacing, so that at the default text size nothing on 홈 scrolls and the action is whole above the tab bar.
- At a text size too large for the screen the page still scrolls, as ADR 0193 has it.

This supersedes ADR 0193's one size on every screen.

## Consequences

- At 68 the mascot is below 128, so it blinks and does not breathe.
- The sky a session's end is told on keeps the mascot at 140.

## Alternatives considered

- **Keep 140 and let the page scroll.** The action is the screen's one purpose and was half covered as the screen opened.
- **Shrink the mascot by the room left.** One of two sizes is checked on two screens; a size that follows the room differs on every phone and state.
