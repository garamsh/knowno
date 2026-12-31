# ADR 0364: Stand every screen's title, back and buttons on one row

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A tab's first screen shared one line between its title and its actions. A pushed screen had a back bar with the actions in it and the title under the bar, so entering a note from the 노트 tab moved the title, the buttons and the search down the screen.
- The note screen added a card with a tonal button of words, where the 노트 tab added a note with a white button of an icon alone.
- Rejected: setting the heights screen by screen. Each screen would have to be kept in step with the others.
- Rejected: pinning the pushed screen's row as a sliver. It covered a row scrolled into view under it.
- Rejected: moving the card editor to the row. Its "미리보기" is a button of words, which leaves no room for the title beside it at a large text size, and a pinned title would take height from the fields.

## Decision

- Every titled screen of `ScreenSkeleton`, and the card preview, draws one row, `ScreenHeader`: the way back, where there is one, the title, then the buttons, `AppSize.headerButton` square.
- The title's first line and the buttons stand at the same height on every such screen, so what follows the row starts at the same height too.
- A long name takes two lines, then ends in an ellipsis; the buttons stay by the first line. A screen reader reads the name whole.
- The title grows with the system text size to 2.0 and no further: beside the way back and two buttons, a larger one breaks a short name inside a word.
- A tab's first screen scrolls its row away with the content; a pushed screen keeps the row above what scrolls.
- The note's "카드 추가" is a button of an icon alone, named so for a screen reader. The empty note's button in its body keeps its words.

This supersedes, on the phone, the tonal "+ 카드 추가" in the header of [ADR 0172](0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md) and [ADR 0248](0248-meet-malangi-on-home-alone-offer-the-chat-once-a-day-in-a-bubble-over-the-mascot-and-open-it-naming-no-note.md). The web keeps it: it has no back bar, so its rows did not move.

## Consequences

- On a narrow phone at a large text size a pushed screen's name has little width beside two buttons, and a long one is cut early.
- A name takes a second line where the line under the bar would have held it on one.
- The card editor, the daily study minutes, sign-in by email, the chat, study, the spreadsheet import, photo import and the Plus page keep rows of their own.
