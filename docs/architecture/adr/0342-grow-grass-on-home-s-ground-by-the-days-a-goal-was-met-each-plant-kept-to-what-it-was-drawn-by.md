# ADR 0342: Grow grass on 홈's ground by the days a goal was met, each plant kept to what it was drawn by

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The streak falls to 0 on one missed day, and nothing on 홈 keeps what the days before it built. The owner chose a meadow that grows on 홈's ground with the days whose goal was met, and only shrinks a little on a day that was not.
- The meadow was drawn on the scene's 400-wide frame ([ADR 0327](0327-fill-home-s-sky-with-a-scene-whose-parts-each-keep-their-own-place.md)): 145 plants, each with the growth it appears at, placed around "n일 연속", the seven days and the button as they stand on that frame.
- 홈 is drawn from 280 px to a 1040 px column, its ground from 299 to more than 400 high, at text scales up to 3.12, so the words and the days stand elsewhere on most screens.
- Rejected:
  - Growing it by the streak itself. One missed day would clear a meadow of months.
  - Growing it by the cards mastered. A note's cover shows that already.
  - Storing the value. It follows from each day's goal and answers, which are stored; a second copy could disagree with them.
  - Stretching the frame to the ground. The plants drawn between the days would stand on them.
  - Placing plants at random where there is room. Two devices, or two visits, would show two meadows, and the drawing is the owner's.

## Decision

- The grass is a number from 0 to 60, counted over the last 365 study days. A day met adds 1. A day partly done, or missed, takes 3. A day that held no card changes nothing. Today adds its 1 once it is met, and takes nothing before it is over. What makes a day met is [ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md)'s.
- It has grown by the square root of its share of 60, so the first days show. The ground takes the meadow's colours by that growth, and each plant appears at its own, at once at least 10 high, or whole where it is lower: smaller, a young plant reads as a dot.
- At 0 the ground is as it was before this decision.
- A plant keeps to what it was drawn by: those on and below the crest to the ridge, those between and under the days to the row of days, those at the sides to the ground's foot. A plant that would touch a day or a word on the ground is left out. The words never move for it.
- A ground wide enough for more than one frame has the drawing in its middle and mirrored ones beside it. The plants grow with it as the scene does.
- The plants on the ridge stand behind the mascot, the others before it and under the words and actions. In the app the ground goes on behind the tab bar.
- The screen a session ends on ([ADR 0343](0343-tell-on-home-s-own-sky-what-a-session-finished-the-day-its-note-or-cards-past-the-day.md)) has the same grass, and says "오늘만큼 풀이 자랐어요" where meeting the goal added a day to it. A full one does not.
- The grass is decoration: a screen reader does not read it, and it takes no tap.
- Both clients count and place it in code of their own, kept to one result by `supabase/fixtures/study-goals/` and `supabase/fixtures/home-scene/`'s `grass.json` and `grass-sizes.json`.

## Consequences

- The number beside the grass and the grass can differ: after one missed day the streak is 0 and the grass is nearly whole.
- At a large text size, or on a short screen, fewer plants stand.
- A user of a year has the same meadow as one of two months.
- The web draws the ground's colour on the server and the plants once the browser has measured the words.
- The grass's colours are the drawing's, held beside it, and no token of the theme.

## Signs the decision was wrong

- "n일 연속" or a weekday is harder to read on the meadow than on the plain ground.
- Users read the grass as a count of cards, or ask why it shrank.
- 홈 drops frames on an older phone.
