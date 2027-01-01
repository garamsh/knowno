# ADR 0331: Keep each study day's goal and what was finished of it, so a streak counts the days a goal was met

> Status: accepted; its goal as the cards of the day's plan, and the later edit's counts standing, superseded by ADR-0366; the day a goal of the daily minutes is kept from superseded by [ADR 0368](0368-store-no-goal-counted-from-the-daily-minutes-so-a-streak-goes-on-counting-the-days-with-an-answer.md); the first day kept superseded by [ADR 0388](0388-open-what-waited-for-a-date-on-2027-01-02.md)
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner decided on 2026-12-27 that a streak counts the days a user finished the day's goal, in place of the days with an answer, and that a day partly done is drawn as far as it was done.
- A day's goal is counted when it is read, from the cards, their memories, the daily minutes and the pace ([ADR 0036](0036-organise-the-app-in-today-decks-and-record-tabs-and-define-the-daily-goal-forecast-and-card-progress.md)), and stored nowhere. Cards deleted later, other minutes or another model change what it would come to, so a past day's goal cannot be counted again. What is left of a past day is its answers.
- A user studies on several devices, some offline, and on builds that know nothing of a goal.
- Rejected:
  - Counting each past day's goal again from today's cards. Deleting a note would rewrite the days it was studied on.
  - Storing only the days a goal was met. A day partly done could not be told from a day missed, nor a day with nothing to study from either.
  - A row an answer. The goal belongs to the day, and the answers are stored already.
  - A direct upsert from each client, the later edit winning. A device that was offline would undo a day finished on another.
  - Refusing a request that holds a day the server does not keep. A device resends a refused request, so one clock set ahead would hold back every answer after it.

## Decision

- `public.study_goals` holds one row a study day a user: its date where the user was, from 04:00 to 04:00; the goal, how many cards the day's plan held; how many of them were finished; whether the plan was finished at any time in the day; and the time of the last edit. A day whose goal is 0 and was not met held no card.
- It does not hold the time a goal was met, which nothing reads.
- A user reads its own rows and writes them only through `save_study_goals`, which merges a day's two copies:
  - a day stays met once either copy is, whatever is added to it later;
  - the counts are the later edit's; of two edits at one time, those with more finished, then the larger goal;
  - a day that held no card never takes the place of one that did, whichever was written later, since a device behind on its sync may take a day for empty.
- A day given twice in one request is merged the same way, and a merge that changes nothing writes nothing, so the row's revision stays and no device pulls it again.
- A study day before 2027-01-04, the day the privacy policy that names these rows takes effect, and a day that has begun in no time zone are left out and not answered as saved; the rest of the request is stored.
- A day without a row is counted from its answers: one answer makes it a day met, as before this decision, so no streak shortens for days before it or on an older build.
- The rows delete with the account. The clients write none for a day before the first one the server keeps.

## Consequences

- Between this change and the clients that write the rows, the table stays empty and every streak is as it was.
- A day's row is written by the device that studied. A day studied on two devices, each offline, is met once either brings the day's answers together and counts them against the goal.
- A date is the user's own, so a day crossed twice while travelling is one row.

## Signs the decision was wrong

- A user's streak breaks on a day they finished.
- Rows are saved for days that no answer or opening of the app explains.

## Errata

- 2026-12-28: §Decision's "whether the plan was finished at any time in the day" did not say what a session left open past 04:00 finishes. The review of #1158 found that such a session met the day it opened in however late it ended: one card answered at 22:00 and the rest at 20:00 the next evening stored the day before as met, and a day once met stays so. A session finishes the day it opened in for 3 hours after that day ends, until 07:00. An answer from 07:00 on leaves that day as it was and counts in the study day it is given in, whose own goal is stored with it. Both clients keep this rule. The decision stands.
