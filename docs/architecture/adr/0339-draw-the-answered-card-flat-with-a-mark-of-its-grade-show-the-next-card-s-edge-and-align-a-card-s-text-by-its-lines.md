# ADR 0339: Draw the answered card flat with a mark of its grade, show the next card's edge, and align a card's text by its lines

> Status: accepted; its web's card heights superseded by ADR-0375
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner chose a drawing of the study screen that keeps its arrangement: only what is pressed or swiped stands on an edge, and the card answered just before is flat, with its grade in its line and in one small mark.
- [ADR 0151](0151-draw-the-previous-study-card-as-one-centred-scrolling-column-on-a-grade-line-put-the-mascot-between-the-cards-finish-on-a-hero-panel-and-redraw-the-record.md) shows the grade by the line's colour alone, so a user who does not tell green from red sees no grade.
- [ADR 0123](0123-step-a-long-card-side-down-through-three-sizes-then-scroll-it-inside-a-card-that-keeps-its-size.md) centres a card's text at every size but the smallest, so a six-line text is centred at one size and a one-line text starts at the side at another. A review of the screens found the two mixed on one card.
- [ADR 0042](0042-show-only-the-previous-and-the-current-study-card-at-one-size-re-decide-the-previous-card-by-a-swipe-and-open-it-on-a-tap.md) gives the two cards one size and shows nothing of the next.

## Decision

- **The previous card** has no edge. Its line is 2.5 px in `knowLine` or `dontKnowLine`, two new colours that hold 3:1 on the surface and the ground. A check or a cross, 18 px in the line's colour, is at its top right corner, 21 from the top and 22 from the right. The mark is not a button and a screen reader does not read it: the card's label names the grade, once.
- **Its text** is 30/38 for the front and 19/28 for the back, 4 apart, 44 in from each side, so no line runs under the mark while it scrolls.
- **The current card** stands on an edge of 5. Behind it, 18 narrower on each side and 13 lower, is a blank card on the same edge while another card is left: one in the queue, or one of the day's not known yet. It holds nothing of the next card, which is neither read nor drawn.
- **The heights** are 250 and 270 at the drawing's size. The phone shares any other height between them in that proportion. The web shrinks both with the window, down to 200 and 216, so its answer buttons stay on screen.
- **Alignment.** A card's text is centred up to three lines and starts at the side past them, whatever its size. The previous card's front and back are aligned together, by the longer of the two.
- **The whole card's dialog** starts every side at the left on both clients, in the previous card's sizes, which are the card's own content and so outside a screen's three type sizes.
- **The card editor's preview** draws its turned side as the previous card is drawn, at its height and insets, on an edge and with no mark.
- **The top bar** is 64 high, with a 24 icon, a 12 px bar on `hairline` and the cards done in bold. The count is 16 where the drawing has 15: photo import's bar, 16, can be above it, beside captions at 13 and the guide's button at 14, and a screen has at most three type sizes ([ADR 0119](0119-draw-every-screen-from-one-radius-scale-one-chip-three-type-sizes-a-press-dim-and-three-haptics-and-a-hidden-blank-as-an-empty-underlined-gap.md)).
- This supersedes, in ADR 0151, the previous card's edge, its 3 px line in `know` and `dontKnowText` and its grade by the line alone; in ADR 0042, the two cards' one size; and in ADR 0123, the alignment by size.

## Consequences

- The grade is told by a shape as well as a colour.
- The previous card's text has 56 px less width than before, so a long one steps down or scrolls sooner.
- The count of a card's lines is one more layout of its text when it is shown.

## Signs the decision was wrong

- Users press the mark, taking it for a way to close the card or change its answer.
- Users take the edge behind the current card for a card they can pull out.
