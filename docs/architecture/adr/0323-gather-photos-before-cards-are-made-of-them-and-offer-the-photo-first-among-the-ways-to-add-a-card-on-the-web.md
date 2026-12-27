# ADR 0323: Gather photos before cards are made of them, and offer the photo first among the ways to add a card, on the web

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- Photos picked on the web were read at once. A photo picked by mistake, lying on its side or out of order was counted against the allowance before the user could see it.
- The 카드 추가 sheet listed four rows of one weight, two of them for photos ([ADR 0150](0150-open-on-a-home-of-today-on-the-hero-with-the-notes-in-a-drawer-keep-the-menu-on-a-note-and-make-a-note-on-a-full-screen.md)), and said nothing of how many photos were left. A user with none left learned it after picking.
- How many photos a plan takes at once is the service's to say, and can change without a release of the web.
- A drag is the way the drawing gives to change the order. A keyboard, a switch and some hands cannot drag.
- Rejected:
  - Reading each photo as it is picked and letting the user take cards out later. The photo has counted by then.
  - The numbers of the plans in the web's code. They would differ from the service's once either changed.
  - Turning the photo already prepared. Each turn would encode it again and lose quality.

## Decision

- Picked photos are gathered on a screen of their own, "사진 n장", where each can be turned and taken out, several put in order, and more added. Nothing is sent before "카드 만들기".
- Leaving that screen with several photos asks first. A photo the browser cannot show is taken out as it is picked, with the reason, and a file picked twice is held once.
- Photos added to a list of cards already made, and the one taken in place of its only photo, are sent at once, without that screen: the user has seen what the reading does by then, and the list is what they work on.
- How many can be gathered is the smaller of what the service says can be picked at once and what is left. Where the service does not say, 10 at once.
- A photo is turned from the file as picked, and what is shown is what is sent.
- The order is changed by dragging, and by two buttons that move the photo shown.
- The 카드 추가 sheet offers "사진" first, as its primary, with what is left, over "엑셀·CSV 파일" and "직접 입력". With none left it says so and when there are some again, in place of "사진".

## Consequences

- Making cards of one photo takes one press more than before.
- Each turn encodes the photo anew. A photo never turned is encoded as it is sent.
- An import of more photos than the plan takes at once is several imports.

## Signs the decision was wrong

- Users leave the gathering screen without making cards more often than they once left the reading.
- Photos are still sent on their side or in the wrong order.
