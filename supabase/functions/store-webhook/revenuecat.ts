/**
 * What RevenueCat says a user is entitled to now: `GET /v1/subscribers/{app_user_id}` with the
 * secret API key (ADR 0241). The plan comes from this read and from what every event so far said of a
 * refund (ADR 0359), so a replayed, duplicated or out-of-order event cannot leave a wrong one.
 */

import { orderNumber } from "./payments.ts";
import type { Purchase } from "./purchases.ts";

const API = "https://api.revenuecat.com/v1/subscribers/";

/** The entitlement that gives plan Pro, shown as 플러스; the plan versions and limits are ADR 0097's. */
export const ENTITLEMENT = "plus";

/** Raised when RevenueCat cannot be reached or answers in a shape the function does not expect. */
export class RevenueCatError extends Error {
  override name = "RevenueCatError";
}

/**
 * Plan `pro` until [endsAt] (null for no end), which may be past, and renewing there, or `null` for
 * no entitlement. The database decides whether an end is past (`private.store_grant_until`).
 */
export type Entitlement =
  | { readonly plan: null }
  | {
    readonly plan: "pro";
    readonly endsAt: string | null;
    readonly renews: boolean;
  };

/** Whether two reads say the same. */
export function sameEntitlement(a: Entitlement, b: Entitlement): boolean {
  if (a.plan === null || b.plan === null) return a.plan === b.plan;
  return a.endsAt === b.endsAt && a.renews === b.renews;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

/** A date field of a RevenueCat object: an ISO timestamp, or null when absent. */
function date(source: Record<string, unknown>, key: string): number | null {
  const value = source[key];
  if (value === undefined || value === null) return null;
  const time = typeof value === "string" ? Date.parse(value) : NaN;
  if (Number.isNaN(time)) {
    throw new RevenueCatError(`RevenueCat answered a bad ${key}`);
  }
  return time;
}

/** The dates of a subscription each of which says its next renewal is not to be expected. */
const NOT_RENEWING = [
  "unsubscribe_detected_at",
  "billing_issues_detected_at",
  "auto_resume_date",
] as const;

/**
 * The subscription of [product] in a subscriber's [subscriptions]. RevenueCat keys a Google Play one
 * by its id without the base plan, `plus` for `plus:monthly` ("Event types and fields", Matching
 * `product_id` to the REST API), and does not say which of the two an entitlement names.
 */
function subscriptionOf(
  subscriptions: unknown,
  product: unknown,
): Record<string, unknown> | null {
  if (!isRecord(subscriptions) || typeof product !== "string") return null;
  const found = subscriptions[product] ?? subscriptions[product.split(":")[0]];
  return isRecord(found) ? found : null;
}

/** The later of [source]'s expiry and its grace period; null for no expiry, a purchase with no end. */
function endOf(source: Record<string, unknown>): number | null {
  const expires = date(source, "expires_date");
  const grace = date(source, "grace_period_expires_date");
  return expires === null ? null : Math.max(expires, grace ?? expires);
}

/**
 * Whether the store is to charge for [subscription] again: a granted or a prepaid one is not. Its
 * `refunded_at` says nothing of it, since a purchase made before this one may be the refunded one.
 */
function renewing(subscription: Record<string, unknown>): boolean {
  const says = (key: string, value: string) =>
    String(subscription[key]).toLowerCase() === value;
  return !says("store", "promotional") && !says("period_type", "prepaid") &&
    NOT_RENEWING.every((key) => date(subscription, key) === null);
}

/** Until when a purchase gives the plan, null for no end, and whether it renews there. */
type Period = { readonly end: number | null; readonly renews: boolean };

/** The period of [source], an entitlement or [subscription] itself, sold by [subscription]. */
const periodOf = (
  source: Record<string, unknown>,
  subscription: Record<string, unknown> | null,
): Period => {
  const end = endOf(source);
  return {
    end,
    renews: end !== null && end === date(source, "expires_date") &&
      subscription !== null && renewing(subscription),
  };
};

/**
 * What is left once the purchase an entitlement names was refunded and ended at [refund]: the one
 * among the others that ends last, or else that end, with no renewal. The others are [subscriptions] and, since Google
 * Play's plans of one product share an entry that shows only the purchase ending last, the
 * [purchases] events told of that none of them shows. Whether such a one is cancelled is not known, so
 * it is taken to renew, which ends no paid plan early.
 */
function afterRefund(
  refund: number,
  subscriptions: readonly Record<string, unknown>[],
  purchases: readonly Purchase[],
): Period {
  const refunded = new Set(
    purchases.filter((p) => p.refundedAt !== null).map((p) => p.orderNumber),
  );
  const shown = new Set(subscriptions.map(numberOf));
  const others: Period[] = [
    ...subscriptions
      .filter((s) => !refunded.has(numberOf(s) ?? ""))
      .map((s) => periodOf(s, s)),
    ...purchases
      .filter((p) => p.refundedAt === null && !shown.has(p.orderNumber))
      .map((p) => ({ end: p.expiresAt, renews: true })),
  ];
  let left: Period & { end: number } = { end: refund, renews: false };
  for (const { end, renews } of others) {
    if (end !== null && end > left.end) left = { end, renews };
  }
  return left;
}

/** The order number of the purchase [subscription] shows. */
const numberOf = (subscription: Record<string, unknown>) =>
  orderNumber(subscription.store_transaction_id);

/**
 * The entitlement `plus` of [appUserId] with its end, the later of `expires_date` and
 * `grace_period_expires_date`, or what [afterRefund] leaves where [told], which answers what events
 * said of the order numbers it is given and of the user's others, says that its purchase was refunded
 * before that. It renews while it has an end, is not in a grace period and its subscription is
 * answered and [renewing]. Throws [RevenueCatError] when RevenueCat cannot be reached or does not
 * answer 200 with the shape; the key is in no message.
 */
export async function read(
  appUserId: string,
  apiKey: string,
  fetchImpl: typeof fetch,
  told: (orderNumbers: readonly string[]) => Promise<readonly Purchase[]>,
  seen: (subscriptions: unknown) => void = () => {},
): Promise<Entitlement> {
  const response = await fetchImpl(API + encodeURIComponent(appUserId), {
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
  }).catch((cause: unknown) => {
    throw new RevenueCatError("RevenueCat could not be reached", { cause });
  });
  if (!response.ok) {
    await response.body?.cancel();
    throw new RevenueCatError(`RevenueCat answered ${response.status}`);
  }
  const body: unknown = await response.json().catch(() => null);
  if (!isRecord(body) || !isRecord(body.subscriber)) {
    throw new RevenueCatError("RevenueCat answered no subscriber");
  }
  // Before the entitlements are judged: a payment is kept whatever they say (ADR 0365).
  seen(body.subscriber.subscriptions);
  const entitlements = body.subscriber.entitlements;
  if (!isRecord(entitlements)) {
    throw new RevenueCatError("RevenueCat answered no entitlements");
  }
  const entitlement = entitlements[ENTITLEMENT];
  if (entitlement === undefined) return { plan: null };
  if (!isRecord(entitlement)) {
    throw new RevenueCatError("RevenueCat answered a bad entitlement");
  }
  const subscriptions = body.subscriber.subscriptions;
  const subscription = subscriptionOf(
    subscriptions,
    entitlement.product_identifier,
  );
  const said = periodOf(entitlement, subscription);
  const shown = Object.values(isRecord(subscriptions) ? subscriptions : {})
    .filter(isRecord);
  const numbers = shown.map(numberOf).filter((n) => n !== undefined);
  // Read after RevenueCat's answer, so a refund kept meanwhile is not missed.
  const purchases = numbers.length === 0 ? [] : await told(numbers);
  const number = subscription === null ? undefined : numberOf(subscription);
  const refund = purchases.find((p) => p.orderNumber === number)?.refundedAt ??
    null;
  // The end stands where it is before the refund, which RevenueCat can have moved it to.
  const { end, renews } = refund === null
    ? said
    : afterRefund(Math.min(refund, said.end ?? refund), shown, purchases);
  return {
    plan: "pro",
    endsAt: end === null ? null : new Date(end).toISOString(),
    renews,
  };
}
