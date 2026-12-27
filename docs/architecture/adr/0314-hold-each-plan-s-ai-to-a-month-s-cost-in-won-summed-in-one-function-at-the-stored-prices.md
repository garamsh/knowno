# ADR 0314: Hold each plan's AI to a month's cost in won, summed in one function at the stored prices

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The assistant is metered by a day's tokens ([ADR 0195](0195-meter-the-assistant-by-a-daily-token-budget-per-plan-charged-when-a-message-ends-shorten-a-resent-reply-and-save-a-draft-after-a-check-call.md)). A plan is sold by the month and the providers are paid in dollars, so a day's tokens do not say what a user costs in the month the plan pays for.
- Tokens do not all cost alike. Output costs several times input, a search is priced by the piece, and an admin may put another model behind a plan or its photo reads.
- Refining cards ([ADR 0310](0310-refine-cards-by-one-request-to-the-assistant-function-that-stores-no-card-and-counts-by-set.md)) spends from the same budget as the chat. The owner wants one limit over both.
- The prices are stored for the admin's estimate, `private.model_prices` ([ADR 0296](0296-count-the-admin-s-figures-from-stored-records-and-ask-the-provider-only-when-the-status-is-opened.md)). A model may be served before anyone enters its price.
- 스페셜 has a daily budget of 3,000,000 tokens as its safety cap ([ADR 0308](0308-give-plus-days-and-photos-as-gifts-beside-both-grants-and-cap-the-plan-with-no-limit.md)).

## Decision

- **Each plan has a limit in won a month**, the calendar month in Asia/Seoul and not one from the day a user pays, in `private.ai_cost_limits`: Free 200, Pro 1,900, Max and 스페셜 none. It holds beside the day's budget, not in its place.
- **One function sums it**, `private.ai_cost_month(user_id)`: the chat, the photos the chat reads, the refinements and the web searches, a failed call too, each at its own model's price at its time. Whatever else is to count is added there. The reads of a photo by `extract-cards` are not in the sum: the plan's photo limit holds them, and their own share, 1,000 won a month, comes with migration `20261227096000`, past which a photo is read but not read on.
- **Nothing before the migration counts.** `counts_from` in the settings is when it ran, and the sum and the searches of a month begin at the 1st or then, whichever is later.
- **A model without a price is charged at a price in the settings**, `private.ai_cost_settings`, which starts at twice what the models served on this date cost, and `admin_unpriced_models` lists the models charged so. The won a dollar is a setting too, 1,450.
- **A user whose month is spent starts nothing**: a message and a refinement are refused, and a queued photo is skipped. What runs is finished. The refusal is `429` `month_limit`, a name of its own.
- **Web searches have their own limits**: Free none, Pro and Max 20 a month and 1 a message, 스페셜 what its configuration says. With none left a message runs without search.
- **스페셜 keeps its daily cap alone**, and has no limit in won.
- An admin who signed in within the last 10 minutes changes the limits, the rate and the settings' price; each change is recorded.

## Consequences

- A change of the rate or of the settings' price costs what the month has used already anew, since the sum is made from the records each time: a user may be held back, or let on, by it. A new price in `private.model_prices` applies from its time, but a model's first price also applies to the calls before it.
- A figure is an estimate, as the admin's is: the provider's bill is not read.
- An unpriced model costs a user more of the limit than it costs the service, until its price is entered.
- An app that does not know `month_limit` shows it as the day's limit.

## Rejected alternatives

- **A weight on the day's tokens by price.** The day would still not add up to the month, and a user would see a budget whose tokens are not tokens.
- **The cost written on each record when it ends.** A price entered late or wrongly would stay in it.
- **A running total for each user.** It would have to be kept right beside the records it repeats.
- **An unpriced model charged nothing, or refused.** The first makes the limit nothing for that model; the second stops a plan because a figure was not entered.
- **The limit in place of the day's budget.** A user could spend the month in one day, and then have nothing until the next.

## Signs the decision was wrong

- Many users of a plan reach the month's limit in its first half.
- The sums of the month are far from the provider's bill.
