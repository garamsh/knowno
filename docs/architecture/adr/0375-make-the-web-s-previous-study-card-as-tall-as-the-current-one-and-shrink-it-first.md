# ADR 0375: Make the web's previous study card as tall as the current one, and shrink it first

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner chose a drawing of the screen a session stops on. At 390 by 844 its previous card is 270 tall.
- [ADR 0339](0339-draw-the-answered-card-flat-with-a-mark-of-its-grade-show-the-next-card-s-edge-and-align-a-card-s-text-by-its-lines.md) gives the two cards 250 and 270. The web drew the previous card at 250 there.
- The previous card stays on screen as a session stops, so a height of its own for that screen would move it with the answer.

## Decision

- **On the web** both card places are 270 tall at their tallest, studying and stopped.
- **A shorter screen** takes the height from the previous card first: it is the greater of 31% of the screen's height and what is left of it beside 574 px, from 200 to 270 px. The current card keeps its 33.5%, from 216 to 270 px.
- **The phone** shares the height between its cards in 250 to 270, as before.
- This supersedes, in ADR 0339, the web's heights.

## Consequences

- The web's study screen is 20 px taller where the screen has the room for it.
- In a narrow window used by a pointer, where the answer buttons take two rows, "마지막 응답 바꾸기" sits 20 px lower and may need a scroll.

## Signs the decision was wrong

- Users take the two cards, now alike in size, for two cards still to answer.
