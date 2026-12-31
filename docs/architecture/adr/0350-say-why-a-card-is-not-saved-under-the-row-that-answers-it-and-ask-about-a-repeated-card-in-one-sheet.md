# ADR 0350: Say why a card is not saved under the row that answers it, and ask about a repeated card in one sheet

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0137](0137-frame-a-card-by-its-blocks-each-block-type-deciding-whether-it-has-a-front-and-a-back.md) refuses a card that shows nothing before the reveal or adds nothing by it. [ADR 0174](0174-undo-every-delete-in-the-card-editor-focus-what-an-add-makes-and-show-what-a-refused-save-refuses.md) says so under the column, below "+ 칸 추가", scrolls there, and closes the keyboard. The sentence names a side, 앞면 or 뒷면, that stands somewhere above it, and the user has to find the row and press it.
- A card that repeats one of its note's opened a sheet on the phone and, on the web, a red line under the column with "그래도 추가" standing alone under it. The web's line did not show which card is repeated or offer a way to it.
- On the phone's sheet the primary was "그래도 추가", which makes the second copy the sheet warns of.
- Rejected: marking the row by a coloured border and leaving the sentence below the column. A colour alone says nothing to a screen reader, and the sentence would still be out of sight of the row.
- Rejected: on the web, reading the repeated card with every refused save's answer. `SaveCardsResult` is what the imports and adding by hand share, and only this sheet draws the card.

## Decision

- What a card as a whole lacks is said where it is answered: under the empty row, 앞면 or 뒷면, of the first 글 that has one on that side; with no such 글, under the first 칸 for what shows before the reveal and the last for what the reveal adds; and under the column only where the card has no 칸.
- A refused save scrolls to that sentence and focuses the row's field, or the 칸's first. This supersedes ADR 0174's "scrolls to the card's error under the column"; a 칸 that cannot be saved on its own still goes first, as there.
- A card that repeats one of its note's opens the same sheet on both clients: "이 노트에 이미 있는 카드예요", the existing card, the secondary "그래도 추가", or "그래도 저장" for an edit, and last the primary, "기존 카드 열기", which opens that card over the draft. Closing either returns to the draft as typed.
- On the web, "그래도 추가" goes on as the button pressed did: after "저장하고 다음 카드" the next card starts.

## Consequences

- The web's editor reads the note's cards once more when a save is refused as a repeat, through `readStoredCard`. Where that read fails, the sheet offers only "그래도 추가".
- While a card is refused, the sentence moves to the other row as the first is filled.

## Signs the decision was wrong

- Users fill the row the sentence stands under when they meant a blank or a photo there. Then the sentence should name the other ways as buttons.
- Users open the existing card and lose track of the draft under it. Then the sheet should save over the existing card in place.
