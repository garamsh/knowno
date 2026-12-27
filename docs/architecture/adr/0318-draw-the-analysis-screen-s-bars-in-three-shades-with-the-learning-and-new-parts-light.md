# ADR 0318: Draw the analysis screen's bars in three shades, with the learning and new parts light

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner settled the drawing of the analysis screen ([ADR 0319](0319-show-an-analysis-of-the-answers-in-place-of-the-record-computed-alike-on-both-clients.md)) in three shades of the brand colour: mastered, learning and new.
- Rejected:
  - Keeping the learning part at 3:1 on the surface (ADR 0147's `chartQuiet`). It is near enough to `accent` to read as mastered.
  - A track of the surface with a 1 px outline, the new cards left empty. It is not the chosen picture.

## Decision

- The screen's bars draw the mastered cards in `accent`, the learning in `progressLearning`, `#A9BDF7` light and `#5571B8` dark, and the new in `progressNew`, `#DCE5FD` light and `#46557F` dark, which is also an empty bar's colour.
- In the light theme `accent` against `progressLearning` is 3.91:1; in the dark theme it is 2.26:1, where the gap, in the surface, parts them. `progressLearning` against `progressNew` is 1.47:1 light and 1.55:1 dark.
- The learning and new parts are under 3:1 on the surface. Nothing is told by them alone: each part's count is written under the bar.
- `chartQuiet` goes.

This supersedes ADR 0147's `chartQuiet`.

## Consequences

- The learning and new parts are told apart by a faint step, and by the words under them.

## Signs the decision was wrong

- Users cannot tell the learning part from the new part.
