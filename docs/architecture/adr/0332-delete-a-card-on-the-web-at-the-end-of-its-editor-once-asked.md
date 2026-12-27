# ADR 0332: Delete a card on the web at the end of its editor, once asked

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0143](0143-edit-a-stored-card-on-the-web-from-its-row-the-later-updated-at-winning.md) opened a stored card in the web's editor and left deleting it to the phone. A web user who made a card by mistake had no way to remove it there but to delete its note.
- The phone ends its editor with "카드 삭제", which asks first, on a card it can edit and on one it can only show.
- The web already deletes a note's cards as the clients do, by a tombstone, then releases the media nothing else holds.
- Rejected: a delete that acts at once with 되돌리기, as the editor's other deletes do. Those act on a draft not yet saved, while this one removes the card and its study history from every device.

## Decision

- The web's editor of a stored card ends with "카드 삭제", in red text at the end of what scrolls. A new card has none.
- It asks "이 카드를 삭제할까요?", saying "이 카드의 학습 기록도 함께 삭제돼요.", the phone's words, over "취소" and a red "삭제".
- It writes the tombstone the phone writes, on the user's own live card alone, then releases the photos and sounds no other live card or note holds.
- A card a later app made, which the editor shows read-only, can be deleted too.

This supersedes ADR 0143's "No delete."

## Consequences

- A card deleted on the web leaves the phone at its next sync.
- An edit under way in the same editor is lost with the card, after the question.

## Signs the decision was wrong

- Users ask for cards back that they deleted on the web.
- Users look for the delete on the note's list and not in the editor.
