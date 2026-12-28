# ADR 0356: State on every OpenRouter request that it is not stored and not trained on

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The functions send OpenRouter photo reads, assistant calls, report judgements and each configuration's check call, from three request builders.
- OpenRouter's `provider` object takes `zdr: true`, which routes only to zero-data-retention endpoints, and `data_collection: "deny"`, which routes only to providers that collect no user data ("Provider Selection", read 2026-12-28).
- A model may have no provider meeting both. OpenRouter then refuses with `404` and a message naming the data policy.

## Decision

- **Every model request states both terms itself**, in `provider`, beside the routing preferences it already holds.
- **`supabase/functions/_shared/openrouter.ts` alone holds OpenRouter's addresses and the terms.** A test refuses an address named by any other file than the senders it lists.
- **The refusal is told apart from a missing model.** A settings check answers `no_provider_for_terms`, which the admin area puts in words, and a log line names it. A user is answered as before.

## Consequences

- A model with no such provider cannot be saved as a draft, and a configuration already serving one fails until its model is changed.
- The list of failed calls does not say why a call failed; only the logs and a settings save do.
- `zdr` filters the model's endpoints, not a server tool's backend, such as the assistant's web search.

## Alternatives considered

- **The terms added by wrapping `fetch` in each function's entry.** A test of a request builder would not see them.
