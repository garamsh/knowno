# ADR 0367: Answer the PDF size Free and Plus each open with their photo limits

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A free user who picks a PDF over the free size is offered 플러스. Whether 플러스 opens that file has to be known before it is bought.
- `extraction_allowance()` answers the size of the caller's own plan. `plan_photo_limits()` answers for both plans, but only their photos ([ADR 0360](0360-answer-what-free-and-plus-each-allow-through-one-read-of-the-two-plans-photo-limits.md)).

## Decision

- **`public.plan_photo_limits()` answers `pdf_max_mb` too**, from `private.photo_terms`, null where the plan opens no PDF.
- Who may call it, its rows and its other columns stay as they were.

This supersedes, in ADR 0360, that the function answers nothing of a plan but its photos.

## Consequences

- A client that reads the columns by name works with the function of either shape, and takes a missing size as not known.
- An admin's change of a plan's PDF size reaches the clients with no release.

## Alternatives considered

- **The size written into the app.** An admin's change would need a release, and an older app would sell 플러스 for a file it does not open.
- **A function of its own.** The page that sells 플러스 and the picker would each ask a second time about the same two plans.
