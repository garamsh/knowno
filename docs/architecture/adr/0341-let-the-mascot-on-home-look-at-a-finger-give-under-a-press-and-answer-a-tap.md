# ADR 0341: Let the mascot on 홈 look at a finger, give under a press and answer a tap

> Status: superseded by ADR-0391
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner asked on 2026-12-27 that the mascot react when it is pressed and follow a finger, and chose to put it in both clients after playing with a sample page.
- 홈's mascot is the way into the chat ([ADR 0248](0248-meet-malangi-on-home-alone-offer-the-chat-once-a-day-in-a-bubble-over-the-mascot-and-open-it-naming-no-note.md)), so a tap on it already does something where the chat is offered.
- It moves by a loop and by gestures of a fixed length ([ADR 0152](0152-let-the-mascot-blink-and-breathe-from-its-own-drawing-and-put-the-launcher-icon-on-cobalt.md)). A finger moves when it likes, and lifts in the middle of anything.
- Rejected:
  - Fixed animations, one a reaction. A press that lifts halfway, or a second tap, would cut one off and jump to the next.
  - Rive or Lottie. ADR 0152 weighed them for the blink; here they would also have to be fed the finger.
  - Taking the tap from the chat's button for the reaction. The way into the chat would then need another.
  - Reacting in every expression. The sleepy one would have to wake, and the happy and sad ones say something that a surprise would talk over.

## Decision

- The mascot on 홈 is played with while it is the thinking one, on both clients:
  - its pupils follow a finger or a pointer anywhere on the screen, its face shifting a little after them, until 2.5 s after it last moved;
  - pressed, it smiles, its body gives, more the lower the press, and it leans towards the finger, up to 15 degrees when that is dragged aside;
  - lifted, it answers with a hop, a sway and a surprise in turn, and goes back to standing as it did after 1.7 s. A press a scroll takes away is answered by the smile alone.
- It moves on springs, stepped by the time since the last frame, so any press can follow any other from where the body is. The rules are written once a client, `MascotPlay`, and held together by shared cases.
- It only watches the pointers. A tap or a scroll goes to what is under the finger all the same, the chat's button among them.
- It is not played with below 128 px, under reduce motion, nor under a sheet or a dialog, and a screen reader is told nothing of it.
- `tools/brand/playing.svg` draws the thinking one in the parts and the moods this needs. At rest it is the thinking drawing.

## Consequences

- The thinking drawing is in two sources, `mark.svg` and `playing.svg`. A test compares the two as painted.
- The web asks for frames only until the springs settle; the phone's mascot ticks while it is on screen as it did.

## Signs the decision was wrong

- Users open the chat when they meant to play, or press the mascot and do not notice that it opens the chat.
- 홈 drops frames while a finger moves over it.
