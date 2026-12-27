# ADR 0302: Let the model open web search for a reply instead of always holding the search tool

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- With web search on, every model call held the provider's search tool ([ADR 0190](0190-serve-the-assistant-from-an-edge-function-that-streams-a-tool-loop-proposes-cards-in-groups-and-commits-what-the-user-checks-under-a-per-plan-daily-limit.md)). In the eval of `tools/eval/assistant/`, a model searched for a question that is no study at all and answered it, against its prompt.
- Whether a request needs a search is a reading of the request. A list of words, such as 찾아 or 최신, misses requests and fires on study material that holds them.

## Decision

- With web search on, the model is offered `open_web_search`, whose definition says when a reply needs one: the user asked for study material to be looked up, or the cards need something that changes. It takes one of those two reasons.
- Once the model has called it, the provider's search tool is sent with the later calls of that message, for the searches the configuration allows. The next message starts without it.
- The provider's tool and the count of searches a message are as they were.

## Consequences

- A reply that searches makes one more model call.
- A model can open search wrongly, but has to state a reason first, and a reply that never opens it cannot search.
- The tools at the head of a request stay the same through a conversation that does not search, which keeps a provider's prompt cache; before, the count of searches left in the search tool changed them.

## Alternatives considered

- **A list of words on the server.** Refused by its misses above.
- **A small model asked first whether to search.** A call on every message, for a tool few messages need.
- **The prompt alone.** It was tried first, and the search it forbade was made.

## Signs the decision was wrong

- Replies say something could not be looked up on a plan with web search on.
- `open_web_search` is called on most messages, or for what is no study.
