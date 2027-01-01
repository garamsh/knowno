# ADR 0358: Answer every feature held closed as open to an admin, through one database function

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Refining, reading a photo again and picking a PDF are held closed by each plan's terms, and a made card's report by a day.
- An admin is read as the plan `special`, so these are closed to an admin wherever they are closed for `special`.
- Six database functions decide the four features, some answering what a client shows and others what the server accepts.

## Decision

- **`private.feature_open(user_id, open)` is the one judgement**: what the plan's term or the day says, and true for a user with a row in `private.admins`.
- **Every function that decides a feature asks it**: `refinement_allowance`, `begin_refinement`, `mark_photo`, `private.reread_plan`, `extraction_allowance` and `private.cap_card_reports`.
- **Both of refining's flags are openings**, `open` and `notes`, so an admin is answered both.
- **Nothing else of the plan changes.** Limits, counts, cost ceilings and what may be picked at once hold as `special`'s terms have them.

## Consequences

- What an admin is shown and what the server accepts from them agree, in the web and in the app.
- A `special` user who is no admin is answered as before.
- An admin's photos are marked for reading again while the plan is closed.
- A new feature held closed has to ask the same function; a function that reads a term by itself closes it to admins.

## Alternatives considered

- **Open the `special` terms.** Every `special` user would have the features, not the admins alone.
- **Put admins on the list of early card reporters.** It would cover one of the four features, and the list would have to follow the role by hand.
- **Ask `private.admins` in each function.** Six copies of one judgement could disagree.
