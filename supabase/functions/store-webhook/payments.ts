/**
 * The payments to keep a record of (ADR 0365), read from two places: the subscriptions RevenueCat's
 * `GET /v1/subscribers/{app_user_id}` answers, whose keys its "customer info" page shows in an
 * example, https://www.revenuecat.com/docs/api-v1/customer-info-model, and a webhook event's body,
 * the one place that says an amount,
 * https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields. A value that did not
 * come is left out, never guessed. Nothing here grants or ends a plan.
 */

/** A payment as `record_store_payments` takes it; a property left out is a value unknown. */
export type Payment = {
  readonly order_number?: string;
  readonly store?: string;
  readonly product?: string;
  readonly plan: "pro";
  readonly paid_at: string;
  readonly expires_at?: string;
  readonly amount?: number;
  readonly currency?: string;
  readonly refunded_at?: string;
  /** When a refund's event happened, the date of a refund no read says one of. */
  readonly refund_seen_at?: string;
  readonly refund_amount?: number;
  readonly refund_reversed?: true;
  readonly sandbox: boolean;
};

/** The payments found, and whether a purchase was passed over for lacking a date of payment. */
export type Found = {
  readonly payments: readonly Payment[];
  readonly unreadable: boolean;
};

const NONE: Found = { payments: [], unreadable: false };

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const text = (value: unknown): string | undefined =>
  typeof value === "string" && value !== "" ? value : undefined;

/** A store's transaction id, which RevenueCat's example answers as a string or a number. */
export const orderNumber = (value: unknown): string | undefined =>
  Number.isSafeInteger(value) ? String(value) : text(value);

const amount = (value: unknown): number | undefined =>
  typeof value === "number" && Number.isFinite(value) ? value : undefined;

/** An ISO timestamp or milliseconds since the epoch, as an ISO timestamp. */
export function time(value: unknown): string | undefined {
  const at = typeof value === "string"
    ? Date.parse(value)
    : typeof value === "number"
    ? value
    : NaN;
  return Number.isNaN(new Date(at).getTime())
    ? undefined
    : new Date(at).toISOString();
}

/** A payment without the properties that are unknown. */
const known = (payment: { [K in keyof Payment]: Payment[K] | undefined }) =>
  Object.fromEntries(
    Object.entries(payment).filter(([, value]) => value !== undefined),
  ) as Payment;

/**
 * The last purchase of each of a subscriber's [subscriptions] that was paid for: a granted one, a
 * trial and one shared by a family are none. A refund from before that purchase is an earlier one's.
 */
export function subscriptionPayments(subscriptions: unknown): Found {
  if (!isRecord(subscriptions)) return NONE;
  const payments: Payment[] = [];
  let unreadable = false;
  for (const [key, subscription] of Object.entries(subscriptions)) {
    if (!isRecord(subscription)) continue;
    const says = (name: string) => text(subscription[name])?.toLowerCase();
    const store = says("store");
    if (
      store === undefined || store === "promotional" ||
      says("period_type") === "trial" ||
      says("ownership_type") === "family_shared"
    ) {
      continue;
    }
    const paid = time(subscription.purchase_date);
    if (paid === undefined) {
      unreadable = true;
      continue;
    }
    const base = text(subscription.product_plan_identifier);
    const refunded = time(subscription.refunded_at);
    payments.push(known({
      order_number: orderNumber(subscription.store_transaction_id),
      store,
      // Google Play's product and base plan, as an event names them.
      product: base === undefined ? key : `${key}:${base}`,
      plan: "pro",
      paid_at: paid,
      expires_at: time(subscription.expires_date),
      amount: undefined,
      currency: undefined,
      refunded_at:
        refunded !== undefined && Date.parse(refunded) >= Date.parse(paid)
          ? refunded
          : undefined,
      refund_seen_at: undefined,
      refund_amount: undefined,
      refund_reversed: undefined,
      sandbox: subscription.is_sandbox === true,
    }));
  }
  return { payments, unreadable };
}

/** The events that are a payment taken. */
const PAID = ["INITIAL_PURCHASE", "RENEWAL", "NON_RENEWING_PURCHASE"];

/**
 * The payment a webhook's [body] tells of: one taken, with its price in the currency paid; a refund,
 * a `CANCELLATION` whose price is negative, "negative for refunds", with the amount given back; or a
 * refund reversed. Any other event tells of none, and neither does one of a trial, a granted
 * purchase or one shared by a family: nothing was paid.
 */
export function eventPayments(body: unknown): Found {
  const event = isRecord(body) ? body.event : null;
  if (!isRecord(event)) return NONE;
  const type = text(event.type) ?? "";
  const price = amount(event.price_in_purchased_currency);
  const refund = type === "CANCELLATION" && price !== undefined && price < 0
    ? -price
    : undefined;
  const paid = PAID.includes(type);
  const reversed = type === "REFUND_REVERSED";
  if (!paid && refund === undefined && !reversed) return NONE;
  const period = text(event.period_type);
  if (
    period === "TRIAL" || period === "PROMOTIONAL" ||
    text(event.store) === "PROMOTIONAL" || event.is_family_share === true
  ) {
    return NONE;
  }
  const at = time(event.purchased_at_ms);
  if (at === undefined) {
    return {
      payments: [],
      unreadable: orderNumber(event.transaction_id) !== undefined,
    };
  }
  return {
    unreadable: false,
    payments: [known({
      order_number: orderNumber(event.transaction_id),
      store: text(event.store)?.toLowerCase(),
      product: text(event.product_id),
      plan: "pro",
      paid_at: at,
      expires_at: time(event.expiration_at_ms),
      amount: paid && price !== undefined && price >= 0 ? price : undefined,
      currency: text(event.currency),
      refunded_at: undefined,
      refund_seen_at: refund === undefined
        ? undefined
        : time(event.event_timestamp_ms),
      refund_amount: refund,
      refund_reversed: reversed ? true : undefined,
      sandbox: text(event.environment) === "SANDBOX",
    })],
  };
}
