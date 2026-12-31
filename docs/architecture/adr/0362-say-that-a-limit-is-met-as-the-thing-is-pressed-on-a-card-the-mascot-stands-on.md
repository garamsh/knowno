# ADR 0362: Say that a limit is met as the thing is pressed, on a card the mascot stands on

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- With none of the month's photos left, "카드 추가" drew a panel in place of "사진" and no "PDF 파일". Whoever opened it to write a card by hand met the limit first, and the sheet looked different from one month's end to the next.
- On a plan of one photo at a time, "플러스 알아보기" stood on the screen of the photo and on a PDF's pages all the while, asked for or not.
- The owner asked that photos look as though they can be used, and that pressing them brings the mascot, which tells and leads to 플러스. Of two drawings they chose the one whose card ends in 홈's meadow.
- The phone has no dialog: every modal is a sheet from the foot ([`frames.md`](../design/frames.md) §Sheet and dialog).
- Rejected: a sheet over the sheet of "카드 추가". Two sheets from the same foot hide which one a drag closes.
- Rejected: stopping once photos are taken or chosen. The work of choosing them is then lost.

## Decision

- What the plan stops looks as it does otherwise, and says so as it is pressed: photos and a PDF with none left, a second photo and a second page on a plan of one at a time. A PDF over the plan's size is told of once it is picked, which is when its size is known, and 플러스 is offered for it only where 플러스 is known to take it.
- It is said by `showMascotDialog`, a card in the middle of the screen: a title, one line, the mascot standing on 홈's hill, and on the meadow under it "플러스 알아보기", where the plan is offered, and "닫기". It holds no price and no amount of 플러스's; the Plus page does.
- Closing it leaves what is under it as it was. Once 플러스 is bought from there, what was pressed goes on: photos or a PDF open, others are asked for beside the one photo, and the page pressed is chosen too.
- The mascot and the plants are 홈's own drawings in its own colours, placed anew for the card's width (`CardMeadow`), and none of them moves. The crest follows the mascot's feet, whatever the words and the buttons take. The mascot is there beside waiting and empty places by this one exception.
- At a large text size or on a low screen the mascot leaves its room to the words and the buttons, and the card scrolls where that is still too little.
- On a plan of one page, pressing another page no longer takes the place of the one chosen: that one is left first. It then does what a second photo does.

This is the phone's one dialog, and supersedes for it the rule that every modal is a sheet. It supersedes, in [ADR 0317](0317-gather-photos-before-cards-are-made-of-them-and-ask-where-they-come-from-after-the-way-to-add-a-card.md), the panel in the photo button's place and the offer beside the one photo.

## Consequences

- Whoever has none left learns it one press later than before.
- Choosing another page on a plan of one takes two presses.
- The web keeps its own words in place, since it sells nothing.

## Signs the decision was wrong

- Users press photos again and again in a month with none left.
- Another screen asks for a dialog of its own.
