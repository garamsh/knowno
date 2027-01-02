# ADR 0391: Play with 홈's mascot in every expression it stands in there, and at both its sizes

> Status: accepted
> Date: 2027-01-02

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0341](0341-let-the-mascot-on-home-look-at-a-finger-give-under-a-press-and-answer-a-tap.md) played with the thinking mascot alone, from 128 px. The mascot on 홈 is happy once the day's goal is met and sleepy on a day with nothing to review, and is 68 px on a screen no higher than 640 ([ADR 0379](0379-draw-home-s-mascot-at-68-on-a-screen-no-higher-than-640-and-close-its-gaps-so-the-action-shows-whole.md)). In each of those a press did nothing.
- Rejected:
  - Squashing the still drawing as one picture in the other expressions. The sleepy one would not open its eyes.
  - Drawing new faces for the press. The drawings in hand already hold open eyes, a smile and closed lids.
  - Looking at a finger anywhere from a 68 px mascot. Its pupils would move by about 2 px for a finger that has nothing to do with it, at a frame asked for on every move.

## Decision

- The mascot on 홈 is played with while it is thinking, happy or sleepy, above 40 px, on both clients. The sad one is not, and is not on 홈.
- A press gives and leans the body in all three, and a tap is answered in turn:
  - thinking: a hop, a sway and a surprise, its face smiling, as ADR 0341 had it;
  - happy: a hop and a sway. It keeps its own smile and takes no other face;
  - sleepy: a press opens its eyes, and they shut again 1.7 s after it lifts. A hop and a sway.
- From 128 px the thinking and happy ones look at a finger anywhere on the screen, and the sleepy one only while it is awake. Below 128 px only a finger that presses the mascot is followed.
- Quick taps do not add up: a mascot still off the ground is not thrown again, nor one still leaning far swayed again.
- One that the page scrolls away from under a finger is not answered by a hop or a sway.
- `tools/brand/playing.svg`, `playing-happy.svg` and `playing-sleepy.svg` draw each in the parts this needs, of shapes the drawings already had.
- The rest of ADR 0341 stands: the springs, the listeners that leave a tap and a scroll to what is under the finger, and no play under reduce motion or under a sheet or a dialog.

## Consequences

- Each of the three expressions is drawn in two sources. A test compares each pair as painted at rest.
- The small mascot, and the sleepy one's played drawing, ask for frames while they are played with; at rest they ask for none beyond what their size's motion already did.

## Signs the decision was wrong

- Users press the small mascot and do not notice that it moved.
- 홈 drops frames while the mascot is pressed or a page is scrolled from it.
