# ADR 0365: Keep each payment's record apart through account deletion, and empty the deleted account's email in the audit log

> Status: accepted
> Date: 2026-12-31

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The privacy policy keeps the transaction records of a 플러스 purchase after account deletion, for the periods of 전자상거래법 시행령 제6조, and names their items.
- Every row of an account deletes with it (`server-auth.md` §Account deletion).
- RevenueCat's [customer info](https://www.revenuecat.com/docs/api-v1/customer-info-model) example shows, for a subscription, `store`, `store_transaction_id`, `purchase_date`, `expires_date`, `refunded_at`, `is_sandbox`, `period_type` and `ownership_type`, with no amount, and one entry per product.
- RevenueCat's [webhook fields](https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields) give `price_in_purchased_currency` ("negative for refunds"), `currency`, `transaction_id`, `purchased_at_ms` and `environment`. They do not say whether a price is before tax and commission, or anything about a partial refund, and a `CANCELLATION` "fires only when the latest subscription period is refunded".

## Decision

- **One table, `legal.payment_records`, one row per payment**: account id, email, store, order number, product, plan, date paid, expiry, amount, currency, date refunded, amount refunded. No foreign key to `auth.users`. The mails about a refund or a complaint are not in it.
- **No role the API serves reaches the schema.** `public.record_store_payments` is the one writer, executed by `service_role` alone, the role `store-webhook` already calls the database with.
- **`store-webhook` writes it** from each read's subscriptions and from the event that called it. An event's values are written to the record only and never grant or end a plan.
- **A value that did not come is null**, so an unknown amount is not 0.
- **A refund no read dates takes the time of its event**, `event_timestamp_ms`; a date a read says stands over it.
- **A granted, a trial and a family's purchase are not recorded**, from a read or an event.
- **A payment is one row** by its order number, or, where either side has none, by the account and the second it was paid. A later call fills what is null; a refund marks the row, also after the account is deleted. No row is begun for a user that does not exist.
- **A failed record takes no plan back.** It is logged with no value; a webhook answers 502 so that it is sent again with its amount, and every later read writes the payment.
- **A test purchase is not a transaction**, so it is kept only for an account marked as a test account, marked `sandbox`, for 30 days.
- **A daily job deletes a row 5 years after its payment or refund.**
- **Deleting an account sets `detail.email` to `""`** in the audit entries about it, by a trigger before the delete. The entries stay.

## Consequences

- A record's amount stays null where only a read told of the payment, and its amount refunded where no event says one.
- A payment that neither a read nor an event told of before a later one replaced it is not recorded.
- A restore recreates the trigger, which a dump leaves out with `auth`.
- The records of complaints, kept 3 years, are the operator's mail.

## Alternatives considered

- **`on delete set null` on a `private` table.** The record needs the account id.
- **A table in `private`.** `private` holds what goes with an account; a schema of its own says what stays.
- **A new database role for the function.** It would need its own key in the function; `service_role` may only execute the one function.
- **The email emptied by `delete-account`.** An account deleted another way would keep it.
- **Test purchases left out entirely.** Nothing would show, before a real payment, that a purchase is recorded.
