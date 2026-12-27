# ADR 0310: Refine cards by one request to the assistant function that stores no card and counts by set

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A user who made cards from a photo wants them changed as a whole: easier, shorter, split, more of them, or as one line says. A chat ([ADR 0190](0190-serve-the-assistant-from-an-edge-function-that-streams-a-tool-loop-proposes-cards-in-groups-and-commits-what-the-user-checks-under-a-per-plan-daily-limit.md)) does it in several turns and holds the whole conversation in each call.
- The clients hold the cards. New cards are not on the server until they are saved.
- The worst a refinement can do is to put a wrong fact on a card the user then learns. A term with two meanings, or one the model does not know, invites it.
- The refinements of new cards are limited on Free, so what is counted must be something the server can check.
- Cloudflare ends a request unanswered for 100 seconds ([ADR 0268](0268-give-a-photo-back-when-its-answer-is-ready-more-than-100-s-after-its-request.md)).

## Decision

- **A route of the `assistant` function**, `POST /assistant/refine`: the client sends stored cards and one ask, `easier`, `shorter`, `split`, `more` or a line of `text`, and gets the changed, added and removed cards in one answer. The chat's routes are unchanged.
- **Nothing is stored but the record.** A refinement is one row of `private.assistant_messages`, charged against the day's token budget as a message is, and one of `private.refinements`, which holds no text. The client applies the answer and keeps what it needs to undo it.
- **A prompt of its own, in code.** It is short, puts the facts above the request, and tells the model to leave a card it is not sure of. It is not a saved prompt version, since the tool it names and the checks of the answer change with it. The model and the provider are those of the plan's assistant configuration.
- **The server keeps what may not change.** The model never sees a photo's or a sound's id and cannot write one; each stays where it was. A card holding one is not removed. A split's first card keeps the id. A card that fails its checks is sent back once and then left as it was, named in `not_done`.
- **Over a limit is refused, never cut**: 100 cards and 20,000 characters a request; for `more`, 300 and 30,000, since it sends every card so none is added twice.
- **The cards go out in calls of at most 25 cards or 4,000 characters, beside each other**, so one answer stays under the output limit and the request ends within 90 seconds. What is done by then is answered, and the rest named.
- **A set is a photo that made cards.** `extract-cards` answers a `set_id`, kept on the call's record. A refinement names the sets its cards are of; a set is the user's own, made cards, was not given back and is at most 7 days old. A refinement counts against each set it names once it changed a card. Without a set it is a note's, which the plan must allow.
- **The terms are data**: `private.refinement_terms` holds for each plan whether refining is open, the refinements of one set and whether notes are open. An admin sets them. Every plan starts closed.

## Consequences

- A client needs no conversation, and a refinement costs one call for each 25 cards.
- The count is of requests against a set, and what a request costs is held by the day's token budget.
- The server does not know whether the cards sent are of the sets named; the request and its tokens are counted all the same.
- A refinement and a chat message of one user do not run at once, since both hold the assistant's one running message.
- A change of the prompt is a deploy, not an admin's edit.
- `private.refinements.reads_photo` tells which model of the configuration the tokens are of, so a cost can be put on each.

## Alternatives considered

- **The chat's own tools, called without a chat.** They propose notes and drafts, load guides and may search the web, each a call more, and their prompt is for a conversation.
- **A function of its own.** It would need its own copy of the keys, the configuration, the budget and the admission.
- **The new cards stored on the server until they are saved**, so that the server knows them. It keeps a learner's cards longer than the request needs, and the count needs only the set.
- **The count kept by the client.** Nothing would check it.
- **One call for all the cards.** 100 cards do not fit in one answer.
- **The answer streamed.** Cards are shown whole after their checks, and 90 seconds is inside what the proxy allows.

## Signs the decision was wrong

- Users undo refinements more often than they keep them, or report a wrong meaning added.
- `not_done` is often not empty, or requests end at the time limit.
