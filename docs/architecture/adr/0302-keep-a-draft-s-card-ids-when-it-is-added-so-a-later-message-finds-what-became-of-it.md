# ADR 0302: Keep a draft's card ids when it is added, so a later message finds what became of it

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A user adds a draft and goes on: "change card 3". The clients keep that a draft was added to themselves and send the draft as it was, so the model took it for one still open. Shown again and added again, a draft for a new note made a second note of the same name with every card twice; one for a note of the user's left out a changed back as a duplicate, and put a changed front beside the old card.
- `add_cards` gave each card an id of its own, so nothing tied a stored card to the draft it came from.

## Decision

- **A card added keeps its id.** `POST /assistant/commit` has `add_cards` store each card under the id its draft gave it. An id that a card of the user's has, a deleted one too, is not given again: that card takes a new one, as every card did.
- **A message with drafts asks for them.** Its drafts' card ids are read among the user's live cards, as the user, 100 a read, and the note of those found. A message without a draft of new cards reads nothing.
- **The model is told the note, not the draft.** The app's note of the draft says which cards were added, to which note, and gives each by its `card_id` as it is there now, so a card its user has changed since is not put back. The cards not added stand as the draft had them.
- **Two drafts of one new note make one note.** The chat goes on with a new note's draft in another draft of the same name, so a commit for a new note writes to the user's live note of that name made since the draft was proposed, if there is one. The model is told that a draft not yet added has no `deck_id`.
- **An added draft is closed.** `revise_cards` and `regenerate_group` refuse it and name `propose_changes`.
- The requests and events are unchanged, so installed clients have this too.

## Consequences

- A draft added before this was deployed is not recognised, and is changed as before.
- One read by primary key, and one for each note found, precede the model's call in a chat that holds a draft.
- A commit for a new note reads the user's notes first. Sent twice, it finds the note the first made, and adds no card a second time.
- A draft whose cards were all deleted from the note is open again.

## Alternatives considered

- **Looking for a note of the draft's name that holds its cards' first-shown texts.** It recognises older drafts, but reads every card key of the notes of that name, loses a card once its user changes its front, and takes a note made earlier for the draft's.
- **The clients saying what was added.** Installed builds do not, and what a client says of the notes may be behind them.
- **A table of drafts added.** A migration and rows to keep, for what the card's own id says.

## Signs the decision was wrong

- Notes of one name made minutes apart by the chat.
- Commits refused for an id already taken.
