# ADR 0327: Fill 홈's sky with a scene whose parts each keep their own place

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0193](0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md) draws 홈 as a flat sky over a ground joined by a hill, and names an empty sky that reads as unfinished among the signs it was wrong. The owner chose a drawing that fills it on 2026-12-27: three clouds, four mountains and four trees, with every word, button and the mascot where they were.
- It is drawn on one 400-wide frame. 홈 is drawn from 280 px wide to a 1040 px column on the web and a tablet's width in the app, at text scales up to 3.12, and its sky gives way to its words.
- Rejected:
  - Scaling the whole frame to cover the sky. The mascot, the hill and the words keep their sizes, so on a wide sky the mountains rise over the words and the trees leave the ridge.
  - One picture a width class. Every change of the drawing is then several, and a window between two of them is cropped.
  - An SVG read on the phone. It needs a package, and the mascot is already drawn from shapes the generator writes.
  - Shrinking the words to keep clear of the clouds. A user sets the text size; the clouds are decoration.
  - Hiding clouds by screen size alone. What they meet is the words, whose width follows the day and the text size.

## Decision

- The scene is one SVG, `tools/brand/home-scene/scene.svg`, its parts named by id. `make brand` writes it as each client's own shapes and colours. A new drawing with the same names needs no other change.
- Each part keeps its own place: the mountains at the foot of either side, the trees on the ridge where it passes under them, the clouds at the sides at their share of the sky's height. The parts grow with a sky wider than 600, by half at most, and a wide sky has more far mountains between the two.
- A cloud or a tree that would reach under the words, the profile button or the mascot is left out. The words never move or shrink for it.
- The clouds drift 10 to either side and the trees lean 1.5 degrees about their foot, each at its own pace. They stand still under reduce motion, and stop while 홈 is not shown or the app is not in the foreground.
- The scene is decoration: a screen reader does not read it.
- "다 했어요" is drawn at 44 in place of today's count at 58, so that it stands clear of the cloud beside it.
- The profile button is white on the dark sky as on the light one: `heroButton`, `onHeroButton` and `onHeroEdge` are alike in both themes, in place of the light blue [ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md) set.
- Both clients place the parts by the same rule in code of their own, kept to one result by `supabase/fixtures/home-scene/layout.json`.
- This adds to ADR 0193, whose screen, hill, words and mascot stand.

## Consequences

- At a large text size, or beside a long line, the sky has fewer clouds or none.
- The web draws the mountains on the server and the clouds and trees once the browser has measured the words, so those fade in.
- The scene's colours are the drawing's, held beside it, and no token of the theme.

## Signs the decision was wrong

- Words on the sky are harder to read than before.
- 홈 drops frames, or uses the battery, on an older phone.
- The trees or clouds look scattered at a width nobody drew.
