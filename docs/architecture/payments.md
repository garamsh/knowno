# Payments

How a purchase becomes a plan: RevenueCat, the `store-webhook` Edge Function, store grants beside admin grants, the plan read for 내 플랜, and what the owner sets up outside the repository. The schema is [`server-plans.md`](server-plans.md)'s §Store plans; MCP's refusal of 무료 is [`mcp.md`](mcp.md)'s §Plan gate.

## Current decisions

- A store purchase is made in the app through RevenueCat, whose app user id is the Supabase user id (the app checks that RevenueCat is logged in with it before any offer, purchase or restore, and sells nothing while it is not, [ADR 0321](adr/0321-sell-and-restore-only-under-the-signed-in-user-s-name-and-sync-a-plan-the-store-shows-ahead-of-the-server.md)). The entitlement `plus` is plan `pro`, shown 플러스; plan versions and limits are unchanged.
- RevenueCat posts every event to the `store-webhook` function with the `Authorization` value the owner set. The function keeps what the event says of a purchase and its refund (below), and treats the event as a trigger otherwise (and the sync route, for the caller alone, does the same read): it reads the current entitlements of every user the event names, by `app_user_id`, `original_app_user_id` or `aliases`, or for a `TRANSFER` by the ids on both sides, with `GET /v1/subscribers/{app_user_id}` and sets or ends the user's store grant ([`server-plans.md`](server-plans.md) §Store plans).
- A store grant never replaces an admin grant or 무제한, and a store event never ends one; each store change is in the audit log.
- A subscription set to renew keeps 플러스 for 6 hours past its end, while the store has yet to report the renewal. A cancelled, paused, prepaid or granted one, and one in its grace period, ends at its end ([ADR 0320](adr/0320-keep-a-renewing-store-grant-for-6-hours-past-its-end-and-read-revenuecat-again-after-each-apply.md)).
- **A refund** ([ADR 0359](adr/0359-end-a-store-grant-at-a-refund-only-where-an-event-named-the-purchase-refunded.md)) ends 플러스 once its event names the purchase the plan rests on, by the store's order number, whether it was whole or partial. Another purchase of the user not refunded keeps 플러스 until its own end. RevenueCat's `refunded_at` decides nothing, since it can be of an earlier purchase; a refund no event names leaves the plan to the end RevenueCat says.
- **Refunding in Play Console.** Refund and revoke together: RevenueCat does not detect a refund that leaves the subscription, and detects one made there within 24 hours. One made from RevenueCat's dashboard is detected at once ("Handle purchase refunds", `https://www.revenuecat.com/docs/subscription-guidance/refunds`, read 2027-01-01).
- Sandbox events grant like production ones.
- **Payment records** ([ADR 0365](adr/0365-keep-each-payment-s-record-apart-through-account-deletion-and-empty-the-deleted-account-s-email-in-the-audit-log.md)). The function writes every payment the reads and the event tell of into `legal.payment_records` ([`server-plans.md`](server-plans.md) §Payment records), after it applies the plan: the amount and currency from the event, the rest from either. The record never grants or ends a plan. A record that fails leaves the plan as applied, is logged as `record: failed` with no value, answers a webhook `502` so that RevenueCat sends it again, and is written by the next read. To see a test purchase's record, mark the account as a test account in admin before buying; its row is marked `sandbox` and lasts 30 days.
- An account deleted while a store subscription is active keeps being billed by the store until the user cancels there, so the app's deletion confirmation says so and offers 구독 관리, and deletion is never blocked (#914, carried out in #912).
- Right after a purchase or restore, and as 설정 or the Plus page opens on a store plan, at most once in 3 minutes, the app calls the function's sync route so the plan does not wait on a webhook: `POST {SUPABASE_URL}/functions/v1/store-webhook/sync` with the user's session as `Authorization: Bearer <access token>` and the project's publishable key as `apikey` (`supabase_flutter`'s `functions.invoke('store-webhook/sync')` sends both). No body is read and the function acts on the caller alone. It answers `200` `{"outcome": "applied", "result": ...}`, then the app reads `my_plan()`; `401` for no valid session; `429` with `Retry-After: 600` past 10 calls in 10 minutes; `502` or `503` where a retry later may help. The app treats a failed call as non-fatal: RevenueCat's webhook still follows.
- The app reads `my_plan()` for 내 플랜: plan, source, the store grant's end or renewal, and the period's photos used and limit.
- The server's grant is the one source of who holds 플러스: the `private` store grant `store-webhook` sets from RevenueCat's current entitlements, beside admin grants, read through `my_plan()`. Every paid gate in the app follows `planProvider`, which reads `my_plan()`, and never RevenueCat's `CustomerInfo`; RevenueCat's SDK is used only to show the offering, buy, restore, name the store's management page and say that the server may be behind, when the app asks it to sync ([ADR 0321](adr/0321-sell-and-restore-only-under-the-signed-in-user-s-name-and-sync-a-plan-the-store-shows-ahead-of-the-server.md)). After a purchase or a restore the app refreshes the plan from the server. Web sales (#895, Toss Payments) and any later direct store integration are other writers of the same grant, and the app and `my_plan()` do not change for them.
- The app is one flow for every store: the build's store gives RevenueCat's public key and a fallback management page (data in `connectPurchases`), RevenueCat's current offering gives the packages `$rc_monthly` and `$rc_annual`, the chosen one is bought, and the plan is read from the server. No widget names a store; the Plus page's copy says "the store" (스토어), and RevenueCat's management page opens for 구독 관리, with the platform's own subscriptions page where RevenueCat gives none: the App Store's, or Google Play's for `app.knowno`.
- The app holds only RevenueCat's public SDK keys, `REVENUECAT_APPLE_API_KEY` and `REVENUECAT_GOOGLE_API_KEY` in `app/config/dev.json` (added by #885), which are not secrets. The two secrets below are in Vault and never in the app, the web or a function secret.

## Records the owner keeps

- The mails about a refund or a complaint are part of the transaction records: keep them in the mailbox, 3 years for a complaint or dispute, 5 for a contract, payment or withdrawal.

## Store identifiers

Fixed once created: a store does not rename them, and no price goes into an ID.

| What | Identifier |
|---|---|
| RevenueCat entitlement | `plus` |
| RevenueCat offering | `default` (current) |
| RevenueCat packages | `$rc_monthly`, `$rc_annual` |
| App Store subscription group | `knowno Plus` |
| App Store products | `app.knowno.plus.monthly`, `app.knowno.plus.yearly` |
| Google Play product | `plus`, base plans `monthly` and `yearly` |

The app reads the packages `$rc_monthly` and `$rc_annual` from the current offering (`default`) and hard-codes no store product ID.

Change rules:

- The app and the server check entitlements only, never a product ID. A grant comes from the entitlement (`plus` → plan `pro`), whichever product sold it.
- New terms of sale get a new ID: Apple `app.knowno.<tier>.<period>[.v<n>]`; Play product `<tier>` with base plan `<period>[-v<n>]`. The first products have no version (`app.knowno.plus.monthly`, `app.knowno.plus.yearly`, Play `plus` / `monthly`).
- A price change stays on the same product.
- Discounts and trials are store offers, not new products.
- Replacing or testing the purchase screen uses RevenueCat offerings (`default`, then `default_<period>` such as `default_2027q1`), not new products.
- A higher tier gets a new entitlement (`pro`, which grants plan `max`, as #599 reserved). On Apple it goes in the same subscription group, `knowno Plus`, so upgrades and downgrades are the store's.

## Owner's steps

Done once, outside the repository. Labels are RevenueCat's and Apple's and may differ; the pages cited in [ADR 0241](adr/0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md) were read 2026-11-10, the dashboard itself was not.

1. **RevenueCat project.** Create a project at `app.revenuecat.com`.
2. **Link the stores.** Add the App Store app as step 12 says and the Google Play app as step 11 says.
3. **Products.** Create the 플러스 subscriptions in each store (the App Store's in step 12, Google Play's in step 11) and add them to RevenueCat's Products.
4. **Entitlement.** Create the entitlement with the identifier `plus` exactly and attach every product to it.
5. **Default offering.** Create the offering marked as current (`default`) and add each store's monthly product to the package `$rc_monthly` and its yearly one to `$rc_annual`, so one package holds the App Store and the Play product.
6. **Secret API key.** In the project's API keys, create a secret key (read access to customer information suffices). Keep it for step 8.
7. **Webhook.** In Integrations, add a Webhooks integration:
   - URL: `https://api.knowno.app/functions/v1/store-webhook`;
   - Authorization header value: a random value of 16 or more printable characters, for example `openssl rand -hex 24`; keep it for step 8;
   - send both environments, since sandbox events grant.
8. **Vault, through admin.** Set each secret in admin's 스토어 비밀값 form, which checks the role and a sign-in within 10 minutes and never shows a value back. Only if the form is unavailable, call the RPC `admin_set_store_secret(name, value)` as an admin with a fresh session's access token: `curl -s -X POST https://api.knowno.app/rest/v1/rpc/admin_set_store_secret -H "apikey: <publishable key>" -H "Authorization: Bearer <admin access token>" -H 'Content-Type: application/json' -d '{"name": "knowno_store_webhook_authorization", "value": "<step 7 value>"}'` answers `"saved"`, then the same with `"name": "knowno_store_api_key"` and the step 6 key. `"reauth"` means sign in again. `admin_store_secrets()` lists which are set and when; `admin_clear_store_secret(name)` removes one.
9. **Where each key goes:**

   | Key | Goes to |
   |---|---|
   | Webhook Authorization value | RevenueCat's webhook integration, and Vault as `knowno_store_webhook_authorization` |
   | Secret API key | Vault as `knowno_store_api_key` only |
   | Apple and Google public SDK keys (steps 12.7 and 11.8) | `REVENUECAT_APPLE_API_KEY` and `REVENUECAT_GOOGLE_API_KEY` in `app/config/dev.json` |

10. **Check.** Use RevenueCat's "send test event"; the function answers 200 `ignored`. A sandbox purchase by a signed-in test user then shows the plan in `my_plan()`. An unset API key answers 503 and RevenueCat retries for about 80 minutes.

11. **Google Play.** Labels are Google Play Console's and RevenueCat's and may differ; the dashboards were not read.
    1. **App.** In Play Console, create the app with the package name `app.knowno` and upload a first build to a testing track (Play sells nothing until a build with the billing permission is uploaded).
    2. **Product.** Under Monetize with Play → Products → Subscriptions, create the subscription with the product ID `plus` and add the base plans `monthly` (auto-renewing, monthly, a grace period of 7 days) and `yearly` (auto-renewing, yearly, a grace period of 14 days), each with its price in KRW and available in Korea alone, then activate them.
    3. **RevenueCat Android app.** In the RevenueCat project add a Google Play app with the package name `app.knowno`.
    4. **Service account.** Following RevenueCat's Google Play setup, create a Google Cloud service account, enable the Google Play Android Developer API and the Cloud Pub/Sub API, invite the account in Play Console's Users and permissions with the permissions RevenueCat lists (view app information and financial data, manage orders and subscriptions), and upload its JSON key to the RevenueCat app. The key is a secret: it goes to RevenueCat only, never to the repository, the app or Vault. Credentials can take hours to be accepted.
    5. **Real-time developer notifications.** If RevenueCat asks for them, create the topic it names (or let it create the topic) and enter the topic in Play Console's Monetization setup; RevenueCat then learns of renewals and cancellations at once.
    6. **Products and entitlement.** Add the Play products `plus:monthly` and `plus:yearly` to RevenueCat's Products, attach both to the entitlement `plus` (step 4), and attach them to the packages `$rc_monthly` and `$rc_annual` of `default` (step 5).
    7. **License testers.** In Play Console's Settings → License testing add the Google accounts that test, and add them to the testing track; their purchases are free and renew on a short cycle.
    8. **Public key.** Copy the Google app's public SDK key (`goog_…`) into `REVENUECAT_GOOGLE_API_KEY` in `app/config/dev.json`. Done; a build made with it opens purchases on Android.
    9. **Check.** A license tester signed in to the Android app buys, the plan shows in `my_plan()`, 구독 관리 opens Play's subscriptions, and 구매 복원 on a second device restores it.

12. **App Store.** Labels are App Store Connect's and RevenueCat's and may differ; the dashboards were not read.
    1. **Agreement.** Accept the Paid Apps agreement in App Store Connect's Business section, with its bank and tax forms.
    2. **Products.** Under the app's Subscriptions, create the group `knowno Plus` and in it `app.knowno.plus.monthly` (1 month) and `app.knowno.plus.yearly` (1 year) at the same level, each with its price in KRW, available in Korea alone, with no introductory offer and Family Sharing off. The first subscription is submitted for review with a new version of the app.
    3. **Billing Grace Period.** Turn it on in the app's Subscriptions; the App Store gives one length for every subscription. Without it a failed renewal ends 플러스 at once.
    4. **RevenueCat App Store app.** In the RevenueCat project add an App Store app with the bundle ID `app.knowno`, and upload an In-App Purchase key made in App Store Connect's Users and Access, with its issuer ID. The app buys through StoreKit 2, whose purchases RevenueCat does not record without this key. The key is a secret: it goes to RevenueCat only.
    5. **Server notifications.** Enter RevenueCat's App Store Server Notifications URL in App Store Connect for production and sandbox, version 2; without them a refund can reach RevenueCat only when the user next opens the app.
    6. **Products and entitlement.** Add both products to RevenueCat's Products, attach them to the entitlement `plus` (step 4) and to the packages `$rc_monthly` and `$rc_annual` of `default` (step 5).
    7. **Public key.** Copy the App Store app's public SDK key (`appl_…`) into `REVENUECAT_APPLE_API_KEY` in `app/config/dev.json`. Done; a build made with it opens purchases on iOS.
    8. **Check.** A TestFlight tester buys in the build, the plan shows in `my_plan()`, 구독 관리 opens the App Store's subscriptions, and 구매 복원 restores it.

Merging the function's pull request deploys it; it reads no function secret. To end store purchases, clear both secrets.

## Rationale

- [ADR 0365](adr/0365-keep-each-payment-s-record-apart-through-account-deletion-and-empty-the-deleted-account-s-email-in-the-audit-log.md) records what is kept of a payment through account deletion, and why.
- [ADR 0241](adr/0241-set-a-paid-plan-from-revenuecat-s-current-entitlements-keep-store-grants-beside-admin-grants-and-refuse-mcp-to-free.md) records the trigger-only webhook, the store grants' own table, the secrets' form and MCP's refusal, with RevenueCat's pages cited.
- [ADR 0320](adr/0320-keep-a-renewing-store-grant-for-6-hours-past-its-end-and-read-revenuecat-again-after-each-apply.md) records the 6 hours, the read after each apply and the use of an event's aliases.
- [ADR 0359](adr/0359-end-a-store-grant-at-a-refund-only-where-an-event-named-the-purchase-refunded.md) records why a refund ends the plan only where an event named the purchase, what RevenueCat's pages say and do not, and how long a refunded user can keep 플러스.
- [ADR 0321](adr/0321-sell-and-restore-only-under-the-signed-in-user-s-name-and-sync-a-plan-the-store-shows-ahead-of-the-server.md) records the check of the customer's name and the app's own sync.

## Open questions

- Whether to add RevenueCat's optional HMAC signature to the header check.
