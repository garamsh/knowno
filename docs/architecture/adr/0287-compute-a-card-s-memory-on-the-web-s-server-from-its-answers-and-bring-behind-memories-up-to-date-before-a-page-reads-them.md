# ADR 0287: Compute a card's memory on the web's server from its answers, and bring behind memories up to date before a page reads them

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A card's memory follows from its answers and its account's models over time, is kept in `card_memories`, and the server names those behind their answers ([ADR 0284](0284-keep-fsrs-7-card-memories-in-new-tables-and-each-account-s-scheduling-model-over-time-on-the-server.md)). The engine computes one from all of a card's answers ([ADR 0282](0282-schedule-with-fsrs-7-beside-fsrs-6-and-date-a-card-by-the-model-in-force-at-its-last-review.md)).
- The browser held a card's state from when its session opened and sent the state after each answer ([ADR 0022](0022-study-on-the-web-with-the-engine-in-the-browser.md)). It knows neither the card's earlier answers nor a change of model made since, and a tab stays open across deploys.
- Installed apps of v1.0.3 and v1.1.2 read and write `card_states` alone, always by FSRS-6. They compute a card again when they pull an answer of it; where a pull is cut short after the answers, the next one only takes the server's state.
- Those apps write no `card_memories`, and a change of model leaves every memory of an account behind at once.

## Decision

- **The browser sends the answer alone.** `recordAnswer` stores it, then computes the card's memory from every answer stored for it and stores that. The answer is saved whether or not the memory is.
- **`recordAnswer` keeps its address and reads past what older tabs send,** so a tab opened before this change goes on saving.
- **A page that shows study state first brings the memories behind their answers up to date:** 500 cards at a time, each card met once a read. A card the engine refuses is passed over, and a memory the server does not store counts for that page alone.
- **After it stores memories, the web looks for answers changed since it read them,** and computes those cards again. A memory stored after a change it does not hold covers as many answers and has a later revision than they do, so the server does not list it as behind.
- **The record computes from the answers,** which it reads anyway for the past weeks, and leaves out a card the engine refuses rather than showing nothing.
- **`recordAnswer` also stores the card's `card_states` row, for those apps:** every answer of the card by FSRS-6, whatever model the account runs. It is stored beside the memory, each whether or not the other is, and again under the same look for changed answers. This web never reads it.
- **It goes once nobody uses v1.0.3, v1.1.2 or another build that reads `card_states`.**
- **The browser computes no state.** This supersedes ADR 0022's state computed in the browser and, on the web, [ADR 0047](0047-read-the-web-record-through-two-server-functions-and-fold-it-through-the-engine-on-the-server.md)'s `study_record_cards` and its card that reads as `unreadable`.

## Consequences

- An account's first page after it moves to the web's new tables, or after a change of model, waits while every reviewed card is computed; the pages after it do not.
- A web build from before this change reads `card_states`, which holds the FSRS-6 state of each card answered on this one.
- A `card_states` row that was not stored stays behind until the card's next answer; the server does not list it.
- An account that may not write computes its behind memories at every page.
- An answer costs the reads of its card's answers and of the account's models, and one for answers changed since, on top of its write.
- A process that stops between storing a memory and that look can leave such a memory until the card's next answer.

## Signs the decision was wrong

- An account's first page after a change of model takes seconds.
- The same cards are computed at page after page.
- The app and the web show different due times for one card.

## Alternatives rejected

- **Computing in the browser from the card's whole history.** Every session would fetch the history of its cards, and a tab left open would go on with the model it started with.
- **A job that computes every account's memories at a change of model.** It would write as each user with the service's own role, which the web does not hold.
- **Refusing the older tabs' answers.** The answers given in them are lost.
