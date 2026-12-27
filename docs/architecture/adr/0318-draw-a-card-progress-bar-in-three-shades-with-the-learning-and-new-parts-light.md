# ADR 0318: Draw a card progress bar in three shades, with the learning and new parts light

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A deck's bar drew the learning cards in `chartQuiet`, 3:1 on the surface (ADR 0147), over the `edge` track. A deck with every card learning and none mastered read as finished.
- The owner chose the three shades of the redrawn 기록 screen for that screen's rows and the 노트 list's alike.
- Rejected:
  - Keeping the learning part at 3:1 on the surface. It is near enough to `accent` to read as mastered.
  - A track of the surface with a 1 px outline, the new cards left empty. It is not the chosen picture.

## Decision

- One bar, `ProgressBar`, in `home` on the phone and the design foundation on the web, draws the mastered cards in `accent`, the learning in `progressLearning`, `#A9BDF7` light and `#5571B8` dark, and the new in `progressNew`, `#DCE5FD` light and `#46557F` dark, with a 2 gap between the parts, 10 high. `progressNew` is also the empty bar's colour. A part with a card is at least 4 wide, out of the widest.
- While no card is mastered and some are learning, the words over or beside the bar count those, "n장 중 m장 외우는 중", in place of ADR 0096's "n장 중 0장 익힘", which read against a filled bar.
- `chartQuiet` goes.
- In the light theme `accent` against `progressLearning` is 3.91:1; in the dark theme it is 2.26:1, where the gap, in the surface, parts them. `progressLearning` against `progressNew` is 1.47:1 light and 1.55:1 dark.
- The learning and new parts are under 3:1 on the surface. Nothing is told by them alone: a row states the mastered count in words, and its screen reader label states all three counts.

This supersedes ADR 0147's `chartQuiet` for a deck's learning share, and ADR 0096's wording of the line while none is mastered.

## Consequences

- A sighted reader learns how many cards are learning from the shade's length alone.

## Signs the decision was wrong

- Users cannot tell the learning part from the new part.
