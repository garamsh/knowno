# ADR 0268: Give a photo back when its answer is ready more than 100 s after its request

> Status: accepted; what counts against a plan's limit amended by ADR-0309
> Date: 2026-12-05

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Issue #1039 moves the server to a self-hosted stack reached through Cloudflare. Cloudflare answers 524 itself when an origin sends no response within 100 s (its "Error 524" support page).
- `extract-cards` answers with one plain response once the photo is read, which can be later than that: a retry may start up to 75 s into a request ([ADR 0130](0130-retry-a-failed-photo-once-within-one-usage-and-record-each-extraction-s-outcome.md)).
- A photo counts against the plan's limit before the model is called, so a caller who never receives the answer would still lose it.
- Released app builds cannot take another response shape, so their answer stays as it is.

## Decision

- When a counted photo's answer is ready more than 100 s after its request arrived, whatever the answer, `extract-cards` gives the photo back: `public.give_back_extraction` marks its usage row, and every count against a limit leaves marked rows out.
- The row and its call record stay, so the photo's cost stays counted.
- The 100 s is one constant, `PROXY_ANSWER_LIMIT_MS`, tied to Cloudflare's limit.
- The rule holds only while the answer is one plain response. It is revisited when a transport that sends bytes before the photo is read lands.

## Consequences

- A caller whose answer did arrive after 100 s, as one can until the cutover puts Cloudflare in front, is not charged for it either.
- A request that ends in an unexpected failure gives nothing back.

## Alternatives rejected

- **Deleting the usage row:** the call record and its cost would go with it.
- **Charging only on success:** it changes a rule beyond the late answer, and a count taken after the model call would let concurrent requests pass the limit.
