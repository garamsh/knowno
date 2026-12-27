# ADR 0285: Compute each card's memory on the device from its reviews, push it, and never pull it

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0282](0282-schedule-with-fsrs-7-beside-fsrs-6-and-date-a-card-by-the-model-in-force-at-its-last-review.md) makes a card's memory and due time one function of its reviews and the models its account ran. The device kept a state it stepped forward from the last one, pulled other devices' states, and had rules for when each wins.
- FSRS-7's memory has one part more than `card_states` holds, on the device and on the server. Earlier builds go on reading and writing the server's `card_states` as they are, and do not know the new tables.
- A session wrote a card's state from the state it opened with, so a review pulled during the session was left out of it until another review arrived.
- Which model an account runs is the server's to say, so that an account moves to FSRS-7 and back without an app release.

## Decision

- **The device keeps `card_memories` in place of `card_states`** (schema v16): the memory's parts, the model that computed it, the due time, and how many reviews it was computed from.
- **Every write of a memory computes it from all the card's stored reviews,** in the transaction that stores the review: an answer, a toggle, a pulled page. Reviews are taken by time, then by id, so two answers of one moment fold alike everywhere.
- **Memories are pushed and never pulled.** A device holding the same reviews and models has the same memories. They are pushed for what reads the server without computing: the web and the assistant.
- **`schedule_models` is pulled whole at the start of each run,** before the reviews, and never pushed. Where it is not what the device holds, every memory is marked to compute again in the transaction that stores it.
- **A run computes again, after its pull, each memory whose review count is not its card's.** That one rule covers a changed model, a memory an earlier version computed, one missing, and a run cut short at any of them. A memory whose card has no review left is deleted.
- **The upgrade keeps each card's state as an FSRS-6 memory of no reviews,** so what was due stays due, and the first run computes it again. A device with an owner or a studied card goes on with FSRS-6 until the server says what the account runs, so an answer given offline is not scheduled by a model the account is not on.
- **Reviews the engine refuses leave the memory as it is,** as ADR 0278 decided for a pulled page, now in the whole run.
- This supersedes, for the device's side of `card_states`: ADR 0005's stored state, ADR 0007's replay from the state a session opened with, ADR 0015's pull and push of states, and ADR 0278's comparison of states and its one refold of an account.

## Consequences

- A device answers with the reviews a sync brought during the session counted.
- The rules that chose between two states are gone, and so is the record of accounts refolded once.
- The server has to hold both tables before a build with this decision syncs with it: without them every run fails, and changes wait on the device.
- A device that signs in pushes every memory it computes, though the server may hold the same one. No device pulls them, so it costs requests and no loop.
- An earlier build's answer reaches the server as a review alone. Its memory is computed by the next device or web page that syncs or reads.
- A build with this decision leaves the server's `card_states` as they are. An earlier build recomputes the state of each card whose review it pulls, so an account may use both.
- A build up to v1.1.2 whose pull stops partway does not recompute the cards of the reviews it had stored. The state a later pull brings corrects them, and a build with this decision pushes none, so such a card can stay due on the earlier build until its next pulled review or an update of the app.
- Turning an account to another model computes and pushes every reviewed card on each of its devices once.

## Alternatives rejected

- **A column for the fast stability in `card_states`.** An earlier build's push would leave it beside a memory it does not belong to.
- **Pulling memories, and keeping the server's where the device agrees.** It needs the rules this removes, for values the device can compute.
- **A flag for memories to compute again.** The review count says it, and is what the server compares too.
- **Computing every memory again on each run.** It costs seconds for a large account at every open.

## Signs the decision was wrong

- Two devices that hold the same reviews show one card with different due times.
- The first run after an upgrade or a change of model is long enough for users to notice.
- An answer is felt to wait on a long history.
