# ADR 0370: Set each card of a note's list in its own box, its front beside its answer, and mark what study hides with a plain fill

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- **A note's card list** drew its cards as one group of rows, each back under its front in a box on a diagonal hatch, in 13 px `ink2` ([ADR 0175](0175-show-every-card-whole-in-a-note-s-card-list-and-mark-what-study-hides-with-one-hatch.md)). Study drew its empty blanks, its filled ones and its photo boxes on the same hatch ([ADR 0176](0176-start-study-s-front-at-a-size-its-length-gives-and-draw-what-study-hides-on-the-hatch.md)).
- **The stripes competed with the words on them**, the answers were the smallest and lightest text of a row, and a short card stacked in two levels, so a screen held few of them.
- **The list of cards just made from a photo or a paste** already set each card in a box of its own, its front and its answer side by side.
- **Alternatives considered:**
  - **The same one group of rows with a plain fill in place of the hatch.** It keeps the back under the front, so a short card stays two levels high.
  - **A fill behind every answer.** On a card with two sides the answer's place already tells it from the front, and a fill on every row marks nothing apart.

## Decision

- **Each card is a box of its own** on the `field` radius, 8 apart, in a note's card list and a public deck's preview, on both clients.
- **A split card** sets its front, in bold, at the left and its answer, at the body size in `ink`, at the right of a hairline, both centred, as the list of cards just made does; where the text size or the width leaves no room for both, the answer is under the front. A side's photo is a square thumbnail and its sound an icon.
- **The answer is not marked on a split card.** Only what stands inside shown text is: a blank, a table's hidden cell, a photo's box and a whole card's added part.
- **The mark is a plain fill.** `hidden` (light `#DFE8FF`, dark `#3A4C7E`) lies behind an answer shown: a blank's in the list, in bold but for a table's cell, and on study's cards, a photo box's once revealed, and a whole card's added part in the list. `hiddenBox` (light `#C1D0FA`, dark `#4E66A3`) fills an empty place: a blank and a photo box on study's cards before the reveal, and a photo box in the list, which shows no photo content under it. On the web they are `--color-hidden` and `--color-hidden-box`. The hatch, its two colours and its painter are removed.
- **A part is cut at eight lines** with an ellipsis, a split side and a whole card's part alike. A cloze whose first blank would end past them still starts near that blank.
- **A list's photo** keeps its thumbnail height, its boxes' answers beside it. A list's table keeps its first three rows, split by lines between rows alone. The photo's corners are rounded, as the thumbnail's are, and the table's first column starts at the row's left line, with the card's other text.
- **The app draws the fill behind an answer in text itself**, rounded, one on each line it takes and as far past its glyphs on either side (`MarkedText`): a text style's background has square corners, takes the spaces around the answer and cannot be padded without moving the text.
- **Study's layout is unchanged**: only the box that hides a place, and the fill behind a shown answer, are drawn anew.
- **Supersedes** ADR 0175's one hatch, its back under its front, its cut at two and three lines and its rows as one group, and ADR 0176's hatch on study's cards. ADR 0175's every card shown whole, with no switch, stands, and so do ADR 0176's sizes and its blank's fixed width.

## Consequences

- A screen holds more short cards, and an answer reads as large and as dark as its front.
- A two-sided card no longer says by a mark which side study hides.
- A long card can take up to eight lines a side, where it took two or three.

## Signs the decision was wrong

- A two-sided card is reported as unclear about which side is the answer.
- A filled box is read as selected or as something to press.
- Long cards are reported as crowding the short ones out of the list.
