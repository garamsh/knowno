# ADR 0348: Say what is missing in one sentence over one action, in the middle of the screen

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A review of every screen on 2026-12-27 found six layouts in the app and three on the web for a list with nothing in it, with 24, 32 or 40 px around them. On the web a search with nothing found was a line at the left with no way out of it.
- The owner chose a drawing: one sentence and one button, in the middle between the header and the menu, the thinking mascot over them only where the user has made nothing yet.
- [ADR 0333](0333-offer-adding-a-card-under-an-empty-note-s-sentence-as-its-primary.md) puts an empty note's words at the top, under the sleepy mascot, over a button as wide as the column.
- The drawing's title is 24 px and its button 54 high. Neither is in the type scale or a button's size, and a new one of each would serve this alone.
- Rejected: `headline`, 20 px, for the title. It is the size of a section's title, and this is the one thing the screen says.
- Rejected: `title`, 26 px, the nearest to the drawing. Under a screen's own title of 28 it is a fourth size beside the body and the tab bar's caption, where [ADR 0119](0119-draw-every-screen-from-one-radius-scale-one-chip-three-type-sizes-a-press-dim-and-three-haptics-and-a-hidden-blank-as-an-empty-underlined-gap.md) allows three.
- Rejected: Pretendard for the searched words inside the title, which [ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md) asks of what a user wrote. The drawing has them in Jua, and so has every question that names a note; a character Jua lacks falls back as it does there.

## Decision

- A screen with nothing to show is one component on each client, `SliverEmptyState` and `EmptyState`: a title of one sentence, a second line where one more helps, and one action, centred in what the screen has left, with at least 40 px over and under them.
- The title is `deckTitle`, the size of the screen's own title, and the button the `regular` size as wide as its words.
- Before the user's first note or an empty note's first card, the thinking mascot stands over it, 132 px, and the action is the primary. No search field is shown.
- A search with nothing found names what was searched, has no mascot, and its action, "검색 지우기", is a secondary button that empties the field. It takes the place of a note's study button and of its count of cards.
- A failure draws no mascot either: the photo that was not read stands over its words, and its actions, up to two, stay at the screen's foot.

This supersedes, in ADR 0333, the sleepy mascot and the width of the button.

## Consequences

- The next step is where the user looks, not at the top right.
- 132 px is over the 128 from which a mascot breathes, so it moves on these screens.

## Signs the decision was wrong

- Users clear a search by the field and never by the button.
