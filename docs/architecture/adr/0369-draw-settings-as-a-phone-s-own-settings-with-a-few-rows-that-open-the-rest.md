# ADR 0369: Draw 설정 as a phone's own settings, with a few rows that open the rest

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- 설정 was one scrolling screen drawn in the app's own surfaces: the screen's ground, round bordered groups, bold row titles, a label over each group and sentences under rows.
- It looked like 홈 rather than like settings, every row weighed the same, and each row added for 플러스 made it longer.

## Decision

- **The first page holds only rows' names and their values now**: the account, 내 플랜 and AI 연결, then 학습, 화면 and 앱 정보. Every other row is on the page one of these opens, and every sentence is on that page.
- **설정 and its pages have a look of their own**: a ground and group colour without the app's blue tint, groups with no border or shadow, row titles at the regular weight, the text font for every title, and a line drawing before a row of the first page. Blue marks only what is chosen or pressed.
- **The account is a card at the top**: its email on one line with where sync stands under it, opening 계정 with the sync row, 로그아웃 and 계정 삭제. 계정 삭제 is two presses from 설정.
- **하루 학습 시간 leaves 설정.** No other function is added or removed.
- **The web's settings keep the same groups and words.**

## Consequences

- The design documents describe 설정 apart from the app's other screens: its frame, its colours, its type and the icons before its rows.
- A new setting goes on the page whose group it belongs to; the first page grows only for a new group.
- A free account reads its photo count on the 플러스 page, which its 내 플랜 row opens.

## Alternatives considered

- **Every row on one screen, tidied.** It shows everything at once and needs scrolling, which leaves the screen as full as it was.
- **The app's surfaces in quieter colours.** It still reads as one of the app's screens rather than as settings.
