# ADR 0311: Name the places of a photo not read in the call that makes its cards

> Status: accepted; its prompt v11 superseded by ADR-0363
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The clients get a screen that makes cards without the chat: from a photo, all of them at once, refined afterwards.
- [ADR 0128](0128-read-clear-material-in-photo-import-and-send-complex-material-to-the-external-ai-integration.md) wrote the prompt for clear material and left handwriting, dense notes and marked-up pages to the external-AI integration. That screen is where such a page is photographed too.
- A learner was not told when a place on the page could not be read, so a missing card looked like one the page does not have.
- App builds in the store go on calling the function with a photo alone.

## Decision

- **The places not read come from the call that makes the cards.** A photo's request may ask for them with `unread`. The model then writes, before the cards, at most three places: a kind, the third of the photo each is in, and a box. The function writes the line a client shows. It answers a box only when the box agrees with the third named beside it, and widens it; otherwise `box` is null. A place that breaks a rule is left out and never costs a card.
- **A client that does not ask gets the answer it got before**, under the same schema and instructions.
- **Prompt v11 is for any material**, print, handwriting or both, of any subject. It asks for every item the material teaches on exactly one card, and says that an item only standing on a card is not asked for yet. It is a file until an eval against the served prompt, v9, decides; an admin then saves and activates it (ADR 0073).
- This supersedes ADR 0128's scope of clear material and its leaving of complex material to the external-AI integration. Its rule for a list's numbering stands.

## Consequences

- A request that asks for the places writes them before its first card, so its cards come a little later.
- A place the model did not notice it could not read is not listed: an empty list is not a promise that the whole page was read.
- Prompt v9 stays served, so handwriting is read as before until v11 is activated.

## Alternatives considered

- **Reading the page to text first and making the cards from the text in a second call.** Rejected: on dense pages it put no more of the page's items on cards than one call did, and it takes two calls.
- **Asking for the places in a call of its own.** Rejected: the photo would be sent twice, and the second reading may fail at other places than the one the cards came from.
- **A box alone, without the third.** Rejected: nothing in the answer would show that a box is wrong.

## Signs the decision was wrong

- Learners open the part of the photo shown for a place and find writing that a card already holds.
- Most answers with a place carry a null box.
- Prompt v11 puts more items on cards than v9 but states more that the material does not say.
