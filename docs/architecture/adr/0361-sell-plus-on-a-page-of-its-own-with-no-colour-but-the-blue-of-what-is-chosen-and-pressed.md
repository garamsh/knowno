# ADR 0361: Sell Plus on a page of its own, with no colour but the blue of what is chosen and pressed

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- 플러스 was offered in a sheet over the screen that led to it. The sheet held the packages, the price said twice, how to cancel, a paragraph on withdrawal and three links, and at a large text size its button was under the fold.
- Who had bought 플러스 had no screen that said what they had: 설정 held it in rows.
- The owner chose, from drawings, a page with little on it, on white in the light theme and near black in the dark one, where blue marks only the package chosen and the button.
- [ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md) gives every button a hard edge, and [ADR 0349](0349-raise-only-what-is-pressed-and-draw-each-shared-part-in-one-shape.md) keeps that edge for what is pressed and says that there is no radio button.
- Rejected: a table of 무료 beside 플러스. It says again what the two lines of the page say, and it needs the limits of both plans to be known.
- Rejected: writing the photos a month into the app. The server holds the limits, so a number in the app would be wrong from the day one is changed.

## Decision

- 플러스 is sold on a page of its own, which every offer in the app opens, and the sheet is gone. Who bought it finds their plan on the same page.
- The page is drawn on `plain`, with `onPlain`, `plainMuted` and `plainLine` for its text and lines. They take the places of the ground, the surfaces, the text and the lines in that page's theme, so its parts are the app's own. Blue is on the chosen package's line and check, and on the button.
- On this page alone, a package to choose is a box in a line with a round check at its start, and a button has no hard edge: `plainPrimary`, and `plainOutline` in a line. The two packages stand open to be compared before one is bought, which a segment, that shows one at a time, would not let them be.
- The photos a month are what the server says of 플러스. While they are not known the page says "사진 더 많이" and sells all the same.
- The page says that the plan renews by itself and can be cancelled in one line over the button. On Android a second line says when a payment is refunded in full; the rest of a refund is left to the terms, which it links.

On this page this supersedes the edge of a pressed thing and "There is no radio button" in ADR 0349, and the hard edge of a button in ADR 0147. Every other screen keeps them.

## Consequences

- The app has four more colours and two more button variants, used by one page.
- A box not chosen is told from the ground by its line, 1.27:1 light and 1.47:1 dark; its check's ring and its words carry it.

## Signs the decision was wrong

- Another screen asks for the neutral ground, so that it is a second look of the app rather than one page's.
- Users press the package expecting it to buy, or do not find the button.
