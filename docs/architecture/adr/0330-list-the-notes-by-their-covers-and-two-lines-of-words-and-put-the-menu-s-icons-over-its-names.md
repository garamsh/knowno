# ADR 0330: List the notes by their covers and two lines of words, and put the menu's icons over its names

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A row of the 노트 tab held a tile, a name, "n장 중 m장 익힘", a bar of the same counts and an "오늘 n" chip: the note's progress twice, and two tinted shapes beside the name.
- A cover painted as far as its cards are learned ([ADR 0325](0325-draw-a-note-s-cover-as-one-of-our-own-pictures-chosen-by-its-name-and-painted-as-far-as-its-cards-are-learned.md)) says it a third time.
- A note whose cards are studied and none yet mastered read "0장 익힘", as one never opened does.
- [ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md) draws the phone's tabs as names alone, and [ADR 0172](0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md) heads the list with "+ 새 노트" in the tonal fill.
- The owner drew the list again around the covers and confirmed the drawing.

## Decision

- **A note's row is its cover and two lines.** The first is its name, whole on as many lines as it takes, with "공개" and today's count; the second is its progress. The progress bar goes from the row.
- **Today's count is words, not a chip**: "오늘 n", its number alone bold in the accent, and nothing at 0.
- **The second line is "n장 중 m장 익힘", or "n장 중 m장 외우는 중" while no card is mastered and some have been studied.** Its count is bold in ink.
- **A new note is made from its icon alone**, 48 square beside the ⋯, named "새 노트" for a screen reader. A note's "+ 카드 추가" keeps its words.
- **The tab bar draws each icon over its name.** The current one's icon is in its own colours over its name in the accent, and the others' in one quiet colour. The web's side menu colours its icons the same.
- **노트 꾸미기 and 새 노트 choose a cover and nothing else.** No screen offers a new photo or a colour. A photo set before stays shown, in the cover's place, until its owner deletes it. `decks.color` stays in the database, unread.
- **The cover of the note opened last spreads when the list is seen again**, once and only where its cards have come further.

## Consequences

- A row says its progress in one line and one picture.
- The learning cards are no longer counted on a row that has any mastered, nor read by a screen reader there.
- A user who wants a photo of their own on a note can no longer add one. An app of before this change still can, and this one draws it.
- The icon of a new note is not named on the screen. It stands where the button with the words stood.

## Alternatives considered

- **Keeping the bar beside the cover.** It would show the same share twice, a finger apart.
- **Keeping "오늘 n" in its chip.** On a list where most notes have cards today, the chips are the strongest shape on the screen, before the covers and the names.
- **"0장 익힘" for a note being learned.** It tells a user who has studied that nothing came of it.
- **Deleting the photos already set.** They are the users' own, and a cover can be chosen in their place at any time.
- **Icons with no names in the tab bar.** 기록 has no picture everyone reads the same way.

## Signs the decision was wrong

- Users look for how to make a note.
- Users ask to put their own photo on a note again.
- A row's painted cover is read as decoration, and users ask how far a note has come.
