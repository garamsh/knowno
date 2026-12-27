# ADR 0333: Offer adding a card under an empty note's sentence, as its primary

> Status: accepted; the sleepy mascot and the button across the column superseded by ADR-0348
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0172](0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md) put "카드 추가" in a note's header in every state and left an empty note's body the sleepy mascot and its sentence.
- A review of every screen on 2026-12-27 found that an empty note then says what is missing in the middle of the screen, and offers the one thing to do as the small tonal button at the top right.
- An empty note draws no "이 노트 학습" ([ADR 0066](0066-open-a-deck-made-by-hand-and-lead-an-empty-deck-and-a-cardless-today-tab-to-adding-cards.md)), so its screen has no primary.
- Rejected: moving the action out of the header while the note is empty. It would jump to the header at the first card, and a user would look for it in two places.

## Decision

- An empty note, on both clients, is the sleepy mascot, "아직 카드가 없어요" and, under it, "카드 추가" in the primary fill across the column.
- It opens the sheet the header's "+ 카드 추가" opens, which stays in the header.

This supersedes ADR 0172's "an empty note included, whose body is the sleepy mascot and its sentence."

## Consequences

- The same words are on an empty note twice, until its first card.
- The note keeps one primary in each state: "카드 추가" while it is empty, "이 노트 학습" after.

## Signs the decision was wrong

- Users open an empty note and leave it without adding a card as often as before.
