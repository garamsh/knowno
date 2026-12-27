# ADR 0320: Keep a renewing store grant for 6 hours past its end, and read RevenueCat again after each apply

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0241](0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md) ends a store grant at the end RevenueCat last reported. A store charges for the next period around that end and reports it later. RevenueCat's "Event types and fields" page (`https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields`, read 2026-12-27) says that Google Play may defer the charge by less than 24 hours, and that "the prior period end may already be past and entitlements empty, without an `EXPIRATION` yet".
- A subscriber entry in RevenueCat's REST API v1 says that a renewal is not to be expected through `unsubscribe_detected_at`, `billing_issues_detected_at`, `refunded_at` and, for a paused one, `auto_resume_date` on the subscription, and through `grace_period_expires_date`.
- The "Event types and fields" page says that a Google Play subscription is keyed in `subscriptions` by its id without the base plan (`premium_sub` for `premium_sub:p1m`), the plan apart in `product_plan_identifier`, and that the plans of one subscription share one entry, the purchase that ends last. It does not say which form an entitlement's `product_identifier` takes.
- Two events for one user may be handled at once. Each call reads RevenueCat and then applies what it read, and nothing orders the two applies as the two reads.
- The same page says that `app_user_id` is the id last seen, `aliases` holds every id of the customer, and a user is looked up by `original_app_user_id` and `aliases`. A purchase made before the user was named belongs to an anonymous id.
- The PM set the length of the leeway and limited it to grants that renew.
- Rejected:
  - Moving the stored end 6 hours on. 내 플랜 and the admin's reads would show a renewal date the store did not give.
  - Leeway for every grant. A cancelled subscription would last longer than was paid for.
  - Refusing an older read by a stored time of the read. An ended grant is deleted, so the time would need a row of its own that outlives it.

## Decision

- A store grant that renews gives its plan until 6 hours past its end. One that does not renew ends at its end.
- A subscription in its grace period, with a billing issue, cancelled, refunded, paused, prepaid or granted by RevenueCat (`promotional`) does not renew, nor does an entitlement whose subscription is not in the answer. The subscription is looked up by the product the entitlement names, then by that name without its base plan.
- The function sends the end it read, past or not. The database alone decides whether it is past.
- After applying the entitlements of every user of an event the function reads them all again, and applies again those whose read differs, at most three times. Past that, or when a read fails, it answers non-200 and RevenueCat retries.
- An event is applied to the user ids among its `app_user_id`, `original_app_user_id` and `aliases`.

## Consequences

- A subscription that ended without RevenueCat saying that it would not renew gives its plan for up to 6 hours more. An `EXPIRATION` within those hours changes nothing (`unchanged`), and with no event after them the grant's row stays and no end is audited, while the plan still ends at 6 hours.
- For those hours `my_plan()` answers a renewal date that is past.
- Each event costs one more read of RevenueCat.
- A subscriber in a grace period reads the day the plan ends, not a renewal.

## Signs the decision was wrong

- Renewals are reported later than 6 hours after the end.
- Calls answer 502 because an entitlement kept changing.
