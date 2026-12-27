# ADR 0321: Sell and restore only under the signed-in user's name, and sync a plan the store shows ahead of the server

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- RevenueCat gives a purchase to the customer its SDK is named as. Naming can fail, with no connection for one, and the SDK then stays named as the user before or as an anonymous customer.
- The server's grant is what opens 플러스 ([ADR 0241](0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md)). RevenueCat retries a failed webhook five times over about 80 minutes. A notice missed past that leaves a paying user on 무료 until the next event.
- RevenueCat may join an anonymous customer to a user id at `logIn`, and its list of events marks the one for a new id on a customer, `SUBSCRIBER_ALIAS`, as deprecated ("Event types and fields", read 2026-12-27).
- Rejected:
  - Opening 플러스 from the SDK's customer. The server would refuse what the app shows as open.
  - Syncing at every start. The sync route takes 10 calls in 10 minutes from a user, and most starts have nothing to sync.

## Decision

- Before it offers, buys, restores or opens the management page, the app checks that the SDK is named as the signed-in user, and names it again when it is not. While that fails, nothing is sold or restored.
- After reading the plan, the app asks the server to sync once and reads the plan again in two cases: the plan is 무료 while the store says that the user holds 플러스, or the plan's renewal date is past.
- The SDK's customer opens nothing. It only decides whether to ask the server.

## Consequences

- With no connection to RevenueCat the purchase sheet says that nothing can be bought now.
- A missed notice is made up for when the user next opens the app or 설정.
- Reading the plan of a user on 무료 also reads the SDK's customer, which the SDK caches.

## Signs the decision was wrong

- Users who paid stay on 무료 after opening the app.
- The sync route answers 429 to users who bought nothing.
