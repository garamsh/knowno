# ADR 0326: Draw every icon a user sees from our own drawings, through one component

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0027](0027-draw-both-clients-in-the-smartman-brand-and-the-v2-screens.md) takes the icons from Lucide: `lucide_icons_flutter` in the app, `lucide-react` on the web. They are thin lines of one colour, beside a mascot and covers ([ADR 0325](0325-draw-a-note-s-cover-as-one-of-our-own-pictures-chosen-by-its-name-and-painted-as-far-as-its-cards-are-learned.md)) drawn as flat shapes in several.
- The app's icons are a font, so nine of its components take an `IconData`. A glyph of a font has one colour.
- The owner asked for a set drawn by us, in the covers' colours.

## Decision

- **Every icon a user sees is one of our own drawings**, 53 of them in `tools/brand/icons/`, written for both clients by `make brand`.
- **One component draws them on each client, `AppIcon`**, given a name of `AppGlyph`, a size, and a colour where the icon is to be of one.
- **A picture icon is in its own colours, and a tool icon in the text's.** Given one colour, either is drawn in it alone, by a second drawing where the first one's shapes would run together.
- **The icon carries no name.** The control it sits in names it for a screen reader.
- **The admin area keeps its 11 icons from Lucide**, and Google's and Apple's marks stay theirs.
- **The screens change together in a later pull request**, with the components that take an `IconData`. The check that refuses Lucide in the code a user sees goes on in that one. Until then both sets are in the code and no screen draws ours.

## Consequences

- An icon is changed by its file and `make brand`, on both clients at once.
- A new icon has to be drawn before it can be used.
- The web's drawings are about 5 KB compressed, in one table that a page drawing any icon loads whole.
- The app drops the Lucide package once the screens have changed. The web keeps `lucide-react` for the admin area.
- Where an icon is drawn at all is still [ADR 0116](0116-draw-an-icon-only-where-it-says-what-the-words-beside-it-do-not-or-follows-the-platform.md)'s.

## Alternatives considered

- **A font of our icons.** It would keep `IconData`, but a glyph has one colour.
- **SVG files read on the device.** The app would need a package to read them, and each icon would be parsed when it is first shown.
- **One file of icons for the web, drawn by reference.** A button that is its icon alone would stay blank until the file arrives.
- **Changing the screens one at a time.** The two sets would sit side by side for as long as it took.

## Signs the decision was wrong

- An icon drawn by us is taken for another thing than Lucide's was.
- Work waits on drawings often enough that Lucide's come back beside ours.
