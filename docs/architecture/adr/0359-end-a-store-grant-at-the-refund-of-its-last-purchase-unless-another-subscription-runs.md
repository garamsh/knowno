# ADR 0359: End a store grant at the refund of its last purchase, unless another subscription runs

> Status: accepted
> Date: 2026-12-28

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0320](0320-keep-a-renewing-store-grant-for-6-hours-past-its-end-and-read-revenuecat-again-after-each-apply.md) reads `refunded_at` only as "will not renew": a refunded subscription kept its plan until the end RevenueCat said. The terms say that the plan a refunded payment gave ends when the refund is processed.
- RevenueCat's pages, read 2026-12-28:
  - "CustomerInfo" (`https://www.revenuecat.com/docs/customers/customer-info`) says that once a refund is detected the customer's information "will be updated to reflect the correct Entitlement status", and not whether `expires_date` moves.
  - "Event types and fields" (`https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields`) says that a refund's event "fires only when the latest subscription period is refunded".
  - The REST API v1 pages (`https://www.revenuecat.com/docs/api-v1/customers`) show `refunded_at` and `purchase_date` in samples and define neither. They do not say whether a renewal or a new purchase clears `refunded_at`.
- An entitlement names one product. After a refunded year and a new month, it may still name the year, which ends later.
- Rejected:
  - Leaving the end to RevenueCat. Nothing documented holds it to the refund.
  - Ending at any `refunded_at`. A subscription bought again could end for the refund before it.
  - Acting on the event's reason. The event stays a trigger alone ([ADR 0241](0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md)), and the sync route has none.

## Decision

- A subscription whose `refunded_at` is no earlier than its `purchase_date` ends at `refunded_at`, or at its own end where that is earlier, and does not renew.
- A `refunded_at` earlier than `purchase_date` is an earlier purchase's. It neither ends the plan nor stops the renewal. This narrows ADR 0320's rule that a refunded subscription does not renew.
- Where the subscription the entitlement names was refunded, the plan lasts to the end of the subscription that ends last among the customer's others not refunded, if any ends after the refund. Every product sold gives `plus`; a tier that does not would need this narrowed.
- The rest of ADR 0320 stands. Admin grants, 스페셜 and gifts are in other tables and are not read or written.

## Consequences

- A refund ends the plan as soon as the function reads it, by the webhook or the sync route.
- `refunded_at` carries no amount, so a partial refund that RevenueCat reports there ends the plan as a whole one does. A refund the store makes without revoking the subscription, which RevenueCat does not report, changes nothing.
- If RevenueCat set `refunded_at` for an earlier period's refund made after a renewal, the paid period would end with it. Nothing read says that it does.
- A plan ended this way comes back only if RevenueCat stops answering the refund or a new purchase follows it.

## Signs the decision was wrong

- A user loses 플러스 while a paid period runs.
- A refunded user keeps 플러스 after the refund's event was applied.
