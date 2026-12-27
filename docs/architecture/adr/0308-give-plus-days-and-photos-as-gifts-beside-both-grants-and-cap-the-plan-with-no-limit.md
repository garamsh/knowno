# ADR 0308: Give Plus days and photos as gifts beside both grants, and cap the plan with no limit

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The owner asked for a way to give a user Plus for some days, or more photos, after an outage or as thanks, with no new plan, the reason recorded and never shown to the user, ending by itself.
- `private.user_plans` holds one grant a user: a few days of Plus written there would replace another grant, would not add up, and would leave no record of what was taken back. Nothing adds photos.
- A photo read is counted against the plan's limit of its period ([ADR 0309](0309-count-only-the-photos-that-made-cards-and-give-back-at-most-10-a-month-on-free-and-50-on-another-plan.md)).
- 스페셜 has no photo limit and no 말랑이 budget.
- The apps in use show a plan source they do not know as unreadable.
- Rejected:
  - Rows in `private.user_plans`, for the reasons above.
  - A new value of `my_plan()`'s `source`, which every released app would fail on.
  - Copying a gift's photos into a counter of its own, which would have to follow every photo given back.

## Decision

- A gift is a row of `private.gifts`: Plus (plan `pro`; `max` is 프로) for 1 to 31 days, or 1 to 200 photos, with a reason, who gave it and when it was taken back.
- Giving takes a request number. The same number gives once.
- A live Plus gift is read below the admin's and the store's grant, and its source is answered as `admin`. Days given while one runs wait behind it. Its last day ends at midnight in Seoul.
- A photo read while a gift gives Plus counts against no other plan's limit.
- A photo past the plan's limit is drawn from a live photo gift, the one ending first, also when the user is already past the plan's limit; one that made no cards comes back to it. Photo gifts end with the month, or with the next one when given from the 25th and asked for.
- Plus days are refused on a user paying for Plus or holding it from an admin, and every gift on an admin, 프로 or 스페셜.
- 스페셜, admins included, gets at most 300 photos and 3,000,000 말랑이 tokens a day, and reaching either is recorded once a day.

## Consequences

- A gift reaches every released app, which shows the plan and the larger limit; only the sentence about it needs a new one.
- 말랑이's photos are charged in tokens, so gifted photos do not help in the chat.
- What was drawn from a gift that ends is no debt on the plan's limit.

## Signs the decision was wrong

- An admin's own use reaches the cap.
- Users ask why gifted photos did not help in the chat.
