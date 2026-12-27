# ADR 0337: Make a note in a sheet of its name and its cover, which the covers replace while one is chosen

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- 새 노트 was a full screen shaped as the card editor ([ADR 0150](0150-open-on-a-home-of-today-on-the-hero-with-the-notes-in-a-drawer-keep-the-menu-on-a-note-and-make-a-note-on-a-full-screen.md)), holding every choice of 노트 꾸미기 under the name ([ADR 0172](0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md)).
- The icons, the colours and the photo are gone from both ([ADR 0330](0330-list-the-notes-by-their-covers-and-two-lines-of-words-and-put-the-menu-s-icons-over-its-names.md)), and the name now chooses the cover ([ADR 0325](0325-draw-a-note-s-cover-as-one-of-our-own-pictures-chosen-by-its-name-and-painted-as-far-as-its-cards-are-learned.md)). What a user must give is the name alone, while the screen still filled itself with 27 covers.
- The cover over the name followed every letter, so typing one word showed several pictures.
- The screen ended in two buttons, "저장" and "저장하고 카드 추가", which differ in a sheet the empty note offers as its own action.
- The owner drew 새 노트 as a sheet and confirmed the drawing.

## Decision

- **새 노트 is a sheet on both clients**: the cover the note will get, unpainted, "표지 바꾸기" under it, the name, focused with the keyboard up, and "만들기". From 1024 px the web centres it, as its other sheets.
- **"만들기" is the one action. It opens the note it made, empty.** With no name it is pale and does nothing, so there is no refusal to read.
- **The cover follows the name once the typing has rested 0.3 seconds.**
- **"표지 바꾸기", or a press on the cover, puts every cover in the same sheet in the name's place**, painted whole, four to a row. A press chooses one and returns to the name. A close or a back returns choosing none.
- **A cover chosen no longer changes with the name.**
- **노트 꾸미기 is the same covers in a sheet, and a press stores the one pressed and closes it.** It has no preview and no "저장". On a note with a photo of before the covers it shows the photo and says that a cover deletes it.

## Consequences

- Making a note takes its name and one press.
- Adding the first card is a press on the note's own page and no longer on 새 노트.
- 노트 꾸미기 stores on one press, and a cover pressed by mistake is changed by pressing another. A photo a cover replaced does not come back.
- A photo set before can no longer be deleted without choosing a cover. The note always shows one or the other, so nothing is lost by it.
- A disabled primary button is pale in the brand's tint on both clients, wherever one is drawn.

## Alternatives considered

- **A second sheet over 새 노트 for the covers.** It would stack two sheets and two backs for one choice, and the name under it would stay hidden anyway.
- **Keeping the covers under the name.** They push "만들기" off a phone's screen with the keyboard up.
- **Keeping "저장하고 카드 추가".** The empty note already leads to adding a card.
- **"저장" in 노트 꾸미기.** One choice of one kind needs no second press to confirm it.
- **Asking before a cover replaces a photo.** The sheet says so before the press, over the photo itself.

## Signs the decision was wrong

- Users make notes and leave them empty more often than before.
- Users report a photo lost to a cover they meant to look at.
- Users do not find how to change the cover, and ask for it.
