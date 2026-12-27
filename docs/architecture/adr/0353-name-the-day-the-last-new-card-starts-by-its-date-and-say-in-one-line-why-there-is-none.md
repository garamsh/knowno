# ADR 0353: Name the day the last new card starts by its date, and say in one line why there is none

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A review of every screen on 2026-12-27 found that "새 카드 모두 시작" over "n일 뒤" does not say what it counts, and that with no new card left the two tiles take the room of an answer to say "약 0장" and "새 카드를 모두 시작했어요".
- [ADR 0090](0090-pick-the-daily-study-minutes-as-one-large-number-between-minus-and-plus-typed-in-place-with-two-tiles-of-what-they-mean.md) rejected a date for two reasons. Neither holds now:
  - **Its width.** What did not fit half the sheet was "M월 D일쯤" with the sentence around it. With the tile's title saying what the date is, the value is the date alone, "1월 3일", about as wide as "16일 뒤". At a large text size the tiles stack.
  - **The time zone.** A count of days needed none, and a date does. Both clients now read today's study day in the user's zone and give its calendar date (`studyDateOf`, `calendarDate`), for 홈's days and 분석. The date is that one plus the count of days ADR 0090 defines, so the two clients agree as they did.
- Rejected: the month and the day alone for every date. At a few minutes a day a large library takes over a year, and "2월 18일" would then name a day a year too early.
- Rejected: "약 0장" beside the reason where the reviews fill the minutes. The reason already says that no card starts.

## Decision

- The second tile is "새 카드를 다 시작하는 날" over the date, "1월 3일", or "오늘". A date 365 days away or more has its year.
- The date is worked out again with every change of the minutes, as they are stepped or typed.
- Where there is no such date, neither tile is drawn and one line takes their place: "새 카드는 모두 시작했어요" with no new card left, and "이 시간은 복습으로 차서 새 카드는 시작하지 않아요" where the reviews fill the minutes.
- The tiles and the line are one live region, so a screen reader hears one give way to the other.

This supersedes, in ADR 0090, the second tile's title, its count of days, and its two sentences as a tile's value.

## Consequences

- The date is an estimate that moves when a day is missed or cards are added, as the count of days was.
- The picker is shorter where there is nothing to say.

## Signs the decision was wrong

- Users take the date for a deadline or a promise, and report it as wrong once it moves.
