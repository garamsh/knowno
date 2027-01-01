# ADR 0368: Store no goal counted from the daily minutes, so a streak goes on counting the days with an answer

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0331](0331-keep-each-study-day-s-goal-and-what-was-finished-of-it-so-a-streak-counts-the-days-a-goal-was-met.md) stores each study day's goal from 2027-01-04 on, and from that day a streak counts the days whose goal was met. That goal is the number of cards the daily minutes the user chose leave room for.
- The owner decided on 2026-12-28 that the daily minutes go away before the first release, and that the app sets the day's goal itself. The two goals are different numbers, and a later record of the app's own goal must not mix with one of the minutes.
- Until 4 January the streak and 홈's grass count a day with an answer.
- An installed app goes on sending the goals of the daily minutes whatever a newer one does.

## Decision

- **No goal counted from the daily minutes is stored.** The first day this goal is kept is one that never comes, on the phone, on the web and in `private.keeps_study_goal`. The server leaves out every day an installed app sends through `save_study_goals`, and refuses none of the rows beside it.
- **Until the app's own goal is recorded, a day with an answer counts as met**, in the streak and the grass, as before 4 January. A goal an earlier build stored on a phone is not read.
- **This does not decide against storing a goal.** The goal the app sets is to be recorded by a decision of its own, in a way that tells it from the ones left out here. The table, its functions and the code that merges and settles goals stay for it.
- The privacy policy's text does not change.
- Rejected:
  - Changing the clients alone. An installed app would store goals of the minutes, and its user's streak would be counted by them on every device.
  - Dropping the table. Installed apps read it in each sync.

## Consequences

- No streak changes on 4 January.
- An installed app that keeps goals counts its own streak by them from 4 January until it is updated, and the web may show that user another streak.
- This supersedes ADR 0331 where it says from which day a goal of the daily minutes is kept.

## Signs the decision was wrong

- `study_goals` holds a row of a goal counted from the daily minutes.
