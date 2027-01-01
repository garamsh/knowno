# ADR 0360: Answer what Free and Plus each allow through one read of the two plans' photo limits

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A page comparing Free with Plus states how many photos each allows.
- The numbers are data: `private.plan_versions` holds each plan's versions with the time each starts, and an admin adds them.
- `my_plan()` and `extraction_allowance()` answer the caller's own plan, and `admin_plan_versions()` answers every version to an admin alone.

## Decision

- **`public.plan_photo_limits()` answers `free` and `pro`**, each with `photo_limit` and `period`, to `authenticated` alone.
- **The version is the one a term beginning now takes** (`private.plan_version_at`), so a version that starts later is answered from its start with no release of a client.
- **It answers nothing of the caller and nothing else of a plan**: no gift, count, cost ceiling or token budget, and neither `max`, which is not sold, nor `special`.

## Consequences

- A client shows the numbers the database holds and states none of its own.
- A user whose term began before a version may be held to the earlier number until its renewal, while the page shows the new one.

## Alternatives considered

- **The numbers written into the app.** A new version would need a release.
- **More columns on `my_plan()`.** It answers one caller's plan, and every reader of it would carry the other plan's numbers.
- **Open `admin_plan_versions()` to users.** It answers every plan and version, and who made each.
