# ADR 0336: Stand the happy mascot with a light smile, moving only as the thinking one does

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The happy mascot shuts its eyes in a wide smile with its arms up over ground ticks ([ADR 0141](0141-polish-the-coral-mascot-make-coral-the-primary-action-and-place-its-expressions-on-both-clients.md)), and wobbles in place ([ADR 0185](0185-wobble-the-happy-mascot-in-place-with-its-ground-still-instead-of-the-hop.md)).
- The owner decided on 2026-12-27 that it stands still with its eyes open and a light smile, with no raised arm and no line on the ground, and confirmed the drawing that does so.
- Its present wobble is a cheer's: the squash, the stretch and the arms' swing go with the raised arms, and have no part to move in the new drawing.
- Rejected:
  - Keeping the wobble on the new drawing. A figure at rest that squashes by 15% reads as a fault.
  - A motion of its own for the smile. The breath and the blink say it is alive, and one motion less is one less to keep alike on two clients.

## Decision

- The happy drawing is the mascot's body with open eyes, a light smile and its arms at its sides.
- It moves as the thinking one does but for the glance: from 41 px it blinks, and from 128 px it also breathes, 1.2% wider and 1.8% shorter about its feet on 3 s.
- No drawing has raised arms or ground ticks, so `arms` and `ground` are no longer parts the drawings name.
- This supersedes ADR 0185, and ADR 0141's drawing of the happy expression. Where each expression appears is as it was.

## Consequences

- Every moment that draws the happy mascot changes with the drawing: the chat's face once cards were added, on both clients.
- Between 41 and 127 px, where it was a still image, it now blinks.

## Signs the decision was wrong

- At the chat profile's 32 px users cannot tell the happy face from the thinking one.
