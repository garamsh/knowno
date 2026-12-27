# ADR 0325: Draw a note's cover as one of our own pictures, chosen by its name and painted as far as its cards are learned

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0103](0103-give-each-deck-an-icon-and-a-colour-stored-as-two-unchecked-keys-and-drawn-on-its-tile-in-place-of-the-initial.md) draws a deck's tile as one of fourteen line icons on a pale colour. Most notes keep the default, so a list of notes is a column of the same tile.
- A row says how far a note has come in a bar and a line of counts beside the tile. The tile itself never changes, whatever the user learns.
- `decks.icon` is a text key no list checks. A client that does not know a key draws the default.
- The owner asked for pictures of our own that say what a note is about and fill with colour as it is learned.

## Decision

- **A cover is one of 27 drawings in `tools/brand/covers/`**, each held unpainted and painted and cut along one line. `make brand` writes them for both clients. A drawing is replaced by its file alone.
- **The picture is chosen in this order**: the one the owner chose; what the note's name says; the subject chosen when publishing, where a picture says it; what the cards' text says; and else one of six pictures that mean no subject, picked by the note's id. An icon chosen before the covers counts as the owner's choice where a picture means the same.
- **A name chooses by its longest listed word.** Two pictures with words of one length choose none, and neither does a name that is no study note's. A wrong picture is worse than none, so a word that divides is left out.
- **`decks.icon` stores the choice**: `cover:<name>` the owner's, `auto:<name>` the cards'. A cover the name or the id gives is computed and never stored, so renaming a note moves it. A key a build does not know counts as none.
- **The painted share is one number from 0 to 1**: each card's interval over the 21 days that make it mastered, no more than 1, averaged over every card. A note with a studied card shows at least 8%, one with a card not yet mastered at most 92%, and only a note mastered whole is painted whole.
- **The share is of the drawing's area.** The generator measures where the cut stands at each twentieth of it, so that 24% looks like 24% whatever the shape.
- **The paint spreads once**, within 0.6 s, when a note just studied has grown, and changes at once otherwise and under reduce motion.
- **The cover is hidden from screen readers.** The words beside it say the count.

## Consequences

- Both clients hold the words, the lines and the drawings from one source, and `supabase/fixtures/cover/` holds the names, cards and shares both are tested on.
- Of the 629 names there, all but ten invented, 408 choose the picture meant, 215 none and six a picture for a name that is no study note's, "영어로 자기소개" among them. The words were tuned on these names, so what other names do is not known from them.
- On the web the 27 covers are one file a theme, about 8.6 KB compressed, and `cover-words.ts` about 4.8 KB.
- A list scrolls a little slower than with an icon in the tile: in a profile build drawn in software, a frame's raster averaged 24 ms against 19 over 300 rows. No device was measured.
- A share between two twentieths is read off a straight line, up to 3% of the area away from what the number says.
- No screen draws a cover yet; the note list is the first to.

## Alternatives considered

- **Colouring in steps, a shape pale before it is full.** Two steps show one card's half and another's whole alike, and what the pale colour meant had to be explained.
- **Moving the cut by the share of the width.** A teapot's spout and handle hold little of it, so the first and last tenths would change nothing visible.
- **Pictures made by a model for each note.** They cost money and time a note, need screening, and look like no one set.
- **Storing the computed cover.** A better word list, or a new name, would not reach the notes already stored.
- **A PNG of each cover and step.** It fixes the size and the steps, and weighs more than the paths.

## Signs the decision was wrong

- Users set covers by hand on notes whose name says the subject.
- Notes of one subject fill a list with one picture and are told apart no better than by the icon.
- A phone drops frames in the note list.
