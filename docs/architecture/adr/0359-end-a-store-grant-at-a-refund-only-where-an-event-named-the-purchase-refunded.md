# ADR 0359: End a store grant at a refund only where an event named the purchase refunded

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The terms say that a refund ends 플러스 at once. [ADR 0320](0320-keep-a-renewing-store-grant-for-6-hours-past-its-end-and-read-revenuecat-again-after-each-apply.md) reads `refunded_at` as "will not renew" and leaves the end to RevenueCat.
- RevenueCat's pages, read 2027-01-01, say:
  - "Event types and fields" (`https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields`): `transaction_id` is the "Transaction identifier from the store", on every purchase event. A refund is a `CANCELLATION`; its price is "negative for refunds", and the reason `CUSTOMER_SUPPORT` is "Customer received a refund". It "fires only when the latest subscription period is refunded". `REFUND_REVERSED` is sent for the App Store alone. `event_timestamp_ms` is when the event was generated, not when what it tells of happened.
  - The same page: in the REST API v1 answer, Google Play's plans of one product "share a single entry, which describes the purchase with the furthest-out expiration date".
  - "Handle purchase refunds" (`https://www.revenuecat.com/docs/subscription-guidance/refunds`): a refund made by Google or in Play Console "may take up to 24 hours" to be detected, and one made there without revoking the subscription is not detected.
  - "Transactions" of the scheduled data exports (`https://www.revenuecat.com/docs/integrations/scheduled-data-exports/transactions`): `refunded_at` is "When a refund was detected". That is the export's field; the REST API v1 pages show a `refunded_at` and define none.
  - The REST API v1 pages show `store_transaction_id` on a subscription in samples. The REST API v2's transactions carry no refund.
- Not said by any page read, so assumed nowhere that would end a paid plan:
  - whether `refunded_at` is cleared by a later purchase of the same product;
  - whether `expires_date` moves to the refund. "CustomerInfo" says only that the answer "will be updated to reflect the correct Entitlement status";
  - whether `store_transaction_id` and an event's `transaction_id` are written alike for one purchase. The samples look alike;
  - what an event's price is after a partial refund, beyond being negative.
- So a date can belong to a purchase before the one shown, and comparing it with `purchase_date` can end a plan bought right after a refund. An order number cannot.
- Rejected:
  - Comparing `refunded_at` with `purchase_date`, for that reason.
  - Leaving the end to RevenueCat. Nothing documented holds it to the refund.
  - Acting on the event in its own call and keeping nothing. The next read, by another event or the sync route, would give the plan back.
  - Reading `legal.payment_records`. It marks a refund by the read's date too, leaves out test purchases, and holds what the law keeps rather than what decides a plan ([ADR 0365](0365-keep-each-payment-s-record-apart-through-account-deletion-and-empty-the-deleted-account-s-email-in-the-audit-log.md)).

## Decision

- The function keeps what an event says of a purchase in `private.store_purchases`, by order number, before it reads RevenueCat: until when it is paid, and whether it is refunded. The later end and the refund or reversal said last stand, whatever order events arrive in. This narrows [ADR 0241](0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md)'s rule that an event is only a trigger, and ADR 0365's that no value of an event ends a plan.
- A refund is a `CANCELLATION` with a negative price or the reason `CUSTOMER_SUPPORT`, whole or partial alike.
- The plan ends at the refund's event where the purchase the entitlement rests on, by `store_transaction_id`, is one an event said was refunded, or at its own end where that is earlier, and does not renew there.
- It then lasts to the end of the user's purchase that ends last among those not refunded, if any ends after the refund: a subscription in the answer, or a purchase an event told of that the answer does not show. The second is taken to renew, as no answer says that it is cancelled, so it counts until 6 hours past its end, as a store grant that renews does (ADR 0320). Every product sold gives `plus`; a tier that does not would need this narrowed.
- `refunded_at` decides nothing of the plan, neither its end nor its renewal, which narrows ADR 0320. Where no event named the purchase refunded, the plan lasts to the end RevenueCat says.
- The rest of ADR 0320 stands. Admin grants, 스페셜 and gifts are in other tables and are not read or written.

## Consequences

- A refunded user keeps 플러스:
  - until RevenueCat detects the refund and its event arrives, up to 24 hours for one made by Google or in Play Console, and up to about 80 minutes more where deliveries fail and are retried;
  - at the longest, where no event ever arrives or its order number is not the one the answer shows, and RevenueCat does not move the end: to the end of the period paid, up to a year for a yearly purchase and a month for a monthly one, and 6 hours more where the subscription is still said to renew;
  - while the subscription lasts, where Google Play refunded it without revoking it, since RevenueCat reports nothing.
- On Google Play, a month bought after a refunded year is not in the answer while the year's end is later. The plan follows that purchase's event, so it begins once that event arrives and not at the app's own sync. Should that purchase move to another account, its event is not found there.
- Where a monthly purchase was changed to a yearly one and the year is refunded, the plan lasts to the month's own end unless an event said that the month was refunded too.
- A refund reversed gives the plan back.
- The rows go with the account. A purchase from before this decision has no row, and a refund of it is still named by its own event.

## Signs the decision was wrong

- A user loses 플러스 while a paid period runs.
- A refunded user keeps 플러스 after the refund's event was applied.
- A test purchase shows a `store_transaction_id` written otherwise than the event's `transaction_id`.
