# ADR 0309: Count only the photos that made cards, and give back at most 10 a month on Free and 50 on another plan

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- A photo is counted before the model is called, and a failed or empty read stayed counted ([ADR 0073](0073-keep-the-extraction-prompt-as-append-only-versions-in-the-database-served-by-an-active-and-an-admin-only-test-label-and-record-what-served-each-call.md)). Only one answered after 100 s was given back ([ADR 0268](0268-give-a-photo-back-when-its-answer-is-ready-more-than-100-s-after-its-request.md)). On a small limit one failure uses up the month.
- Each counted photo's call already records its outcome ([ADR 0130](0130-retry-a-failed-photo-once-within-one-usage-and-record-each-extraction-s-outcome.md)). A request that was stopped leaves none.
- A photo's request ends in about 135 s ([ADR 0130](0130-retry-a-failed-photo-once-within-one-usage-and-record-each-extraction-s-outcome.md)).
- A failed read costs what a good one costs.
- The PM decided that a failure and a photo with no cards do not count, that a number a month bounds it, and that Free's is 10.
- Rejected:
  - Calling `give_back_extraction` for each failure. A request that was stopped calls nothing, so it would need a scheduled job as well.
  - Counting a photo only once its cards are recorded. Photos sent at once would pass the limit together.

## Decision

- A photo does not count against its plan's limit when its call ended `no_cards`, `invalid_output` or `model_error`, a timeout among them, when it was given back, or when it has had no outcome for 5 minutes.
- Until then a photo counts, so one still being read holds its place. One whose outcome is recorded later counts by that outcome.
- At most 10 photos a calendar month in Seoul are left out on Free, and 50 on another plan. Past that a photo counts whatever became of it, and the limit is told as before.
- One function, `private.photos_counted`, holds the rule for every read of a limit's use.
- Every usage row and call record stays, so the cost stays counted.

## Consequences

- The rule reaches every released app, which sees only the count.
- A photo that made cards whose answer never reached the user still counts, unless it was answered after 100 s.
- The photos that failed earlier in the month of the deploy stop counting too.
- The number given back follows the plan held now, so when a user with many failures on a paid plan moves to Free in the same month, the failures past Free's number count.

## Signs the decision was wrong

- Users reach the number given back in a month without meaning to.
- The cost of the photos left out grows faster than that of the photos counted.
