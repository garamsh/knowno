# ADR 0317: Gather photos before cards are made of them, and ask where they come from after the way to add a card

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A photo was read as soon as it was taken. The camera takes one at a time, so photos taken with it could be read together only by adding them one by one to a list already made.
- A sideways photo, a wrong one, or pages picked out of order were found once they had been read and counted.
- The sheet of ways to add a card held the camera and the album as two of its rows. A further way to start would have made it a list of five without a first choice.
- How many photos a plan takes at once is the server's to say, and differs between plans.
- Rejected:
  - Turning a photo when "돌리기" is tapped. Each turn encodes the photo again, which takes a moment and loses a little of it.
  - Keeping the gathered photos on the device. They would be a second kind of unfinished import to offer again, for photos the user can pick again.
  - A drag alone for the order. It cannot be done with a screen reader or a switch, and is hard to find.

## Decision

- Photos are gathered on a screen of their own first. Nothing is sent until the user asks for the cards there.
- On it a photo can be turned, left out, moved in the order and joined by others, from the camera and the album alike.
- A drag moves a photo, and so do two buttons beside the strip, which say to a screen reader where it then stands.
- A turn is drawn at once and made on the photo's pixels once, when the cards are asked for.
- The gathered photos are held in memory alone. Leaving several asks first.
- As many may be gathered as the plan takes at once and the period leaves, by the server's own numbers. An import still holds 50 in all.
- "카드 추가" offers photos as its one primary button, and the other ways as a group of rows under it. Where the photos come from is asked in a second sheet, the same one wherever photos are added or replaced.
- Once the period's photos are used up, that button gives its place to when they are back and, where it is sold, to the plan with more.
- The rows of these two sheets carry an icon, as the card editor's add sheet does.
- Supersedes ADR 0067's one sheet holding the photo's sources and its retake from the same source, ADR 0094's 50 photos in one pick, and ADR 0116's words alone for the rows of these two sheets.

## Consequences

- An import from one photo takes one tap more in the sheets and one on the gathering screen.
- An app closed while photos are gathered loses them.

## Signs the decision was wrong

- Photos are never turned, moved or left out before the cards are made.
- Users add a card by hand less often now that it is the sheet's last row.
