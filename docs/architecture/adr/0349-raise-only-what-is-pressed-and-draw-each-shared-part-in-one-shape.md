# ADR 0349: Raise only what is pressed, and draw each shared part in one shape

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A review of every screen on 2026-12-27 found that [ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md)'s hard edge under every card, group and row makes a list of settings or a card being read look like a button, and stacks a raised button on a raised box.
- It found one of a few chosen in four shapes, what is on in ink here and blue there, a screen's title beside its ✕ on some screens and under it on others, ⋯ and ⋮ for one menu, and a ring in a card's row that reaches nearer one side of the group than the other.
- Rejected: keeping a group's edge and taking the edge from the buttons inside it. A button would then look like the text beside it.

## Decision

- An edge says that the thing is pressed. A button, a row alone that opens or chooses, and a control such as the segments has one. A card, a group and a row that only tells has none; a row pressed inside a group says so by its ›, and a button inside a group keeps its edge.
- One of two or three that switches the screen at once is a segment, the chosen one on `primary`. One of a list in a sheet is a row with ✓ at its end. There is no radio button.
- What is on is blue: a check, a switch, a toggle chip and a chosen cell in `accent`, a segment in `primary`.
- A screen's title is under its ✕ or ‹, on the gutter, in `deckTitle`. A study session has none.
- The menu of other actions is ⋯: at the top of a screen on a raised square of 48, and bare inside a group.
- A field in a row of the card editor draws no border, with the focus or a problem too: the caret and the words under it say those. A field that stands alone has a line of 1, and `accent` of 2 while it is typed in. A table's cell is its own box, so it keeps its line.
- The web's menu has the phone's corners, 16.

This supersedes, in ADR 0147, the edge of a card, a group and a row that is not pressed.

## Consequences

- A group is told from the ground by its fill alone, which in the light theme is white on `#EEF3FF`.
- A field in the card editor shows the focus by its caret alone, which a user who looks for a ring has to find.

## Signs the decision was wrong

- Users press what only tells, or do not press a row inside a group.
- Users of a keyboard lose which field they are in.
