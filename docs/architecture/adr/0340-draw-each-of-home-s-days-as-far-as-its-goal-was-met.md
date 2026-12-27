# ADR 0340: Draw each of 홈's days as far as its goal was met

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- 홈 draws the last seven study days as dots, one filled by any answer ([ADR 0193](0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md)). The streak over them now counts the days a goal was met ([ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)), so a dot filled by one card would stand beside a streak it did not add to.
- The owner asked for today to fill only once its goal is met, or in proportion to it.
- Grass is to grow behind the days, in greens the present dots were not measured on.
- Rejected:
  - Filling today only once it is met. A day begun would look like one not begun until its last card.
  - A share as a ring drawn around, like a gauge. At 28 across, a ring's part reads less clearly than a level, and a day not met needs its whole ring to be seen.
  - Telling a day that held no card apart by a mark of its own. It asks nothing of the user, and a screen reader says it.

## Decision

- Each day is a circle 28 across over its weekday, today's last:
  - a day whose goal was met is full, in blue, with a check;
  - any other is an empty circle with a ring in blue, and a day partly done is filled from below by the share of its goal finished, in a pale blue;
  - today, until it is met, has its ring and its fill in the mascot's coral. Once it is met it is drawn as any day met.
- Today's share is its plan's: the cards done, of those done and those left.
- A screen reader hears how each day stands: "월요일, 채움", "화요일, 20장 중 5장", "수요일, 볼 카드 없음", "목요일, 안 함".
- The days, their rings and check, the weekdays and the streak's count take colours of their own, alike on both clients, each measured on the ground and on the greens to come: text at 4.5:1, and what tells the days apart at 3:1.
- This replaces ADR 0193's dots, and the count in `accent`. The rest of ADR 0193 stands.

## Consequences

- The cards answered on each of the last seven days are no longer read out on 홈. 기록 holds them.
- Before the first day whose goal is kept, a past day with one answer is drawn as met, as the streak counts it, while today is drawn by its plan.

## Signs the decision was wrong

- Users ask why a day they studied on shows no check.
- A day partly done is taken for one still loading.
