/**
 * What RevenueCat says a user is entitled to now: `GET /v1/subscribers/{app_user_id}` with the
 * secret API key (ADR 0241). An event is only a trigger; the plan comes from this read, so a
 * replayed, duplicated or out-of-order event cannot leave a wrong one.
 */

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

/**
 * When the last purchase of [subscription] was refunded, or null. A refund from before that purchase
 * is an earlier one's: RevenueCat does not document whether a later purchase clears it.
 */
function refundOf(subscription: Record<string, unknown>): number | null {
  const refunded = date(subscription, "refunded_at");
  const bought = date(subscription, "purchase_date");
  return refunded !== null && bought !== null && refunded < bought
    ? null
    : refunded;
}

/** The later of [source]'s expiry and its grace period; null for no expiry, a purchase with no end. */
function endOf(source: Record<string, unknown>): number | null {
  const expires = date(source, "expires_date");
  const grace = date(source, "grace_period_expires_date");
  return expires === null ? null : Math.max(expires, grace ?? expires);
}

/** Whether the store is to charge for [subscription] again: a granted or a prepaid one is not. */
function renewing(subscription: Record<string, unknown>): boolean {
  const says = (key: string, value: string) =>
    String(subscription[key]).toLowerCase() === value;
  return !says("store", "promotional") && !says("period_type", "prepaid") &&
    refundOf(subscription) === null &&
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
 * What is left once the subscription an entitlement names was refunded at [refund]: the subscription
 * among [subscriptions] that ends last, bought beside it or after it, or else the refund itself.
 */
function afterRefund(refund: number, subscriptions: unknown): Period {
  let left = { end: refund, renews: false };
  for (
    const other of Object.values(isRecord(subscriptions) ? subscriptions : {})
  ) {
    if (!isRecord(other) || refundOf(other) !== null) continue;
    const { end, renews } = periodOf(other, other);
    if (end !== null && end > left.end) left = { end, renews };
  }
  return left;
}

/**
 * The entitlement `plus` of [appUserId] with its end, the later of `expires_date` and
 * `grace_period_expires_date`, or what [afterRefund] leaves where it was refunded before that. It
 * renews while it has an end, is not in a grace period and its subscription is answered and
 * [renewing]. Throws [RevenueCatError] when RevenueCat cannot be reached or does not answer 200 with
 * the shape; the key is in no message.
 */
export async function read(
  appUserId: string,
  apiKey: string,
  fetchImpl: typeof fetch,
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
  const refund = subscription === null ? null : refundOf(subscription);
  const said = periodOf(entitlement, subscription);
  // A refund after the end changes nothing: the plan ended there.
  const { end, renews } =
    refund === null || (said.end !== null && said.end < refund)
      ? said
      : afterRefund(refund, subscriptions);
  return {
    plan: "pro",
    endsAt: end === null ? null : new Date(end).toISOString(),
    renews,
  };
}
