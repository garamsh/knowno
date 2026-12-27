# ADR 0315: Read a photo again with a stronger model when its user asks, once within a day, known by a keyed mark of it

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A photo's answer may name places that were not read ([ADR 0311](0311-name-the-places-of-a-photo-not-read-in-the-call-that-makes-its-cards.md)), and a page may be read wrongly with no place named. A learner who sees that had nothing to press but another photo, which counts against the plan.
- A stronger model reads such a page better and costs many times more, so it cannot read every photo.
- The function stores no photo. A request to read one again brings the photo itself, and nothing told whether it is the one the cards came from.
- The month's cost of a user's AI is summed in one function ([ADR 0314](0314-hold-each-plan-s-ai-to-a-month-s-cost-in-won-summed-in-one-function-at-the-stored-prices.md)).

## Decision

- **Only the user starts it.** `extract-cards` takes a photo with `reread`, the set of cards to make anew. The places not read are for the client to recommend it by; the server neither reads again by itself nor asks for a reason.
- **The new cards take the place of all the set's.** The stronger model reads the photo whole, by the prompt that makes the plan's cards, in one call whose reply is cut at 6,000 tokens and not read on. The set's id stays, so its refinements go on with the count they had. The client keeps the cards before for an undo.
- **Once for each photo, on every plan**, beside each plan's limits a month and a day. A read that failed or made no card counts toward none of them; a photo is begun at most three times. It is no photo of the plan's photo limit.
- **The photo is known by a mark kept for a day**: an HMAC of the user's id and of the photo as the model is sent it, its pixels, colours and orientation alone ([ADR 0298](0298-let-a-picture-leave-as-its-pixels-their-colours-and-its-orientation-alone.md)), under a key derived from the function's service role key for this alone. A mark 24 hours old is held against no more, and an hourly job deletes it. After that the photo cannot be read again. Only the photos of an open plan are marked.
- **Its cost is part of the month's**, at its own model's price, a failed call's tokens too. A month spent refuses it. A model without a price reads nothing, since the sum would charge it as the cheap models it assumes.
- **The model and the terms are settings of an admin**, every plan closed at first.

## Consequences

- The photo must come back with the same compressed pixels, colours and orientation: a client keeps the bytes it sent, and one resized, turned or compressed anew since is refused as another photo. What else the file holds changes nothing.
- A photo read before its user's plan was opened has no mark and cannot be read again.
- Changing the service role key makes the last day's marks match nothing.
- A call that timed out reports no tokens, so the sum counts nothing for it.
- A read holds back another read, and a message running holds back a read, but a read holds back no message.

## Alternatives considered

- **The server reading again by itself when places were not read.** Rejected: the places miss some badly read pages and name some well read ones, so it would spend on the wrong photos.
- **Merging the new cards into the old.** Rejected: the two readings word an item differently, and nothing tells which card replaces which.
- **Keeping the photo on the server.** Rejected: the function's promise is that a photo is not stored, and the device has it.
- **A plain SHA-256 of the photo.** Rejected: it is the same for every user and anyone holding a photo could test for it.
- **A secret of its own for the mark.** Rejected: one more value to set and keep, for a mark that lives a day.

## Signs the decision was wrong

- Many reads are refused as another photo while the user sent the same one.
- Users read again and then undo it.
- Many ask after the day has passed.
