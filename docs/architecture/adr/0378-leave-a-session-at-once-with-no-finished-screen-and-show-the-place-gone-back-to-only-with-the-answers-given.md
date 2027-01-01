# ADR 0378: Leave a session at once with no finished screen, and show the place gone back to only with the answers given

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A session with an answer was left through a screen on 홈's sky ([ADR 0343](0343-tell-on-home-s-own-sky-what-a-session-finished-the-day-its-note-or-cards-past-the-day.md)), which moved as the session met the day ([ADR 0351](0351-move-the-finished-screen-once-as-a-session-meets-the-day-from-today-s-circle-to-the-grass.md)). It stood between the user and the screen they came from, which shows the count, the streak and the grass itself.
- 홈 now moves as today's goal is first seen met there ([ADR 0380](0380-move-home-once-as-today-s-goal-is-first-seen-met-there-and-keep-what-was-seen-on-the-device.md)), so the change the screen told of is told without it.
- The owner chose that the screen goes on both clients, and that 홈 gains no line in its place.
- The screen left behind was read before the answers. Going back to it draws the old count, streak and grass until it is read again.
- Rejected:
  - Keeping the screen for a day met alone. Leaving would still take one more step on the day it matters, and 홈 would move after it a second time.
  - Going back at once and letting the values change in view. A count that was just lowered would show its old figure first.
  - On the web, revalidating from the write. [ADR 0169](0169-read-the-pages-that-show-study-state-again-in-the-browser-once-an-answer-saved-after-they-were-read-lands.md) rejected that for each answer, and the pages it keeps read again only after they are shown.

## Decision

- The close, the goal's card's "오늘은 여기까지" and "완료" leave a session at once, for where it was opened from: 홈 or a note. On the web a page opened by its address leaves for 홈.
- A session with no answer of its own is left as before.
- The phone, with an answer given, first reads again the counts of the screens under the study screen, for at most one second, and takes no press meanwhile. The back does the same. The writes are the repository's and go on after the screen.
- The web, with an answer given, sends the waiting writes and then loads the page it leaves for anew, so the server draws it from what is stored. Where a write fails again the screen asks as before; leaving then opens the page within the app, which keeps the study screen and its waiting answers.
- The browser's back is unchanged.
- This supersedes ADR 0343 and ADR 0351. 홈 keeps the order of movement ADR 0351 set, as ADR 0380 says.

## Consequences

- The cards answered and the time they took are told nowhere once a session is left; 분석 holds the record.
- On the web, leaving a session with an answer shows the next page as fast as a first load, not as fast as a move within the app.
- On the web, a browser's back after answers still shows the page as kept until it is read again.

## Signs the decision was wrong

- Users ask whether their study was saved, or how much they did.
- Leaving a session on the web is reported as slow, or on the phone as stuck.
