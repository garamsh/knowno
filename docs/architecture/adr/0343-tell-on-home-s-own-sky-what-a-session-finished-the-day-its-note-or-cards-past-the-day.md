# ADR 0343: Tell on 홈's own sky what a session finished: the day, its note or cards past the day

> Status: superseded by [ADR 0378](0378-leave-a-session-at-once-with-no-finished-screen-and-show-the-place-gone-back-to-only-with-the-answers-given.md)
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A session ends in a sheet over the cards, "오늘 학습을 다 했어요", with the cards, minutes and streak in one line and the question whether to go on ([ADR 0189](0189-ask-whether-to-go-on-in-a-sheet-once-the-day-s-plan-is-done-in-place-of-the-completion-card.md)).
- The sheet says the day's study is done after one note, though other notes still have cards today. The streak beside it no longer grows until every note's are done ([ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)), so the two contradict each other.
- The owner chose a full screen drawn as 홈 is, so that finishing leads back to 홈 and not to another place.
- Rejected:
  - Keeping the question whether to go on once the goal is met. It asks for more at the moment the day is done; 홈's "학습하기" and a note's button lead there still.
  - One title for every end, with the difference in small print. What was finished is what the user wants to know first.

## Decision

- Once no card of the session is left, a screen on 홈's sky and ground takes the place of the cards, on both clients. It says what was finished:
  - the day's goal over every deck: "오늘 목표를 채웠어요", the whole day's cards and minutes over every deck, and what tomorrow is expected to take;
  - the session's own decks while others have cards left today: "이 노트는 다 했어요", the session's cards and minutes, and the cards left today with their minutes;
  - cards past the goal, or on a day that held none: "더 공부했어요", with the session's cards and minutes.
- A session left open past the day it opened in is told by today, as 홈 would: while today has cards left, in any deck, "이 노트는 다 했어요" and what today has left; only with none left, one of the other two.
- The happy mascot stands on the hill, and the streak and its seven days stand on the ground, where 홈 has them.
- "완료" leaves, and is the primary. While other decks have cards left, "이어서 학습" beside it is the primary, and opens a session over every deck in this one's place.
- Tomorrow is read once the answers are stored. Its line is left out where it cannot be read, and where it holds no card.
- A session no longer goes on past the day's cards by itself. One opened with none left today takes them, as before.
- This supersedes ADR 0189, its sheet, its question and its "그만하기".

## Consequences

- The last answer can no longer be seen or changed once it is given; before, the sheet covered it.
- Going on past the goal takes one more step, through 홈 or the note.
- 홈's scene, its streak and the web's frame of its sky are shared, so they move from `home` to `design` and `study`.

## Signs the decision was wrong

- Sessions past the goal fall away, and users ask where to study more.
- Users answer the last card wrongly and look for a way back to it.
- "이 노트는 다 했어요" is read as the day being done.
