/**
 * What RevenueCat's events say of a purchase by the store's order number (ADR 0359): until when it was
 * paid, and that it was refunded or a refund of it reversed. RevenueCat's
 * `GET /v1/subscribers/{app_user_id}` dates a refund without saying of which purchase, and keeps one
 * purchase per product, so these are kept and read beside it. The fields are those of
 * https://www.revenuecat.com/docs/integrations/webhooks/event-types-and-fields.
 */

import { orderNumber, time } from "./payments.ts";

/** What one event says of the purchase [orderNumber]. */
export type Said = {
  readonly orderNumber: string;
  /** The end of what was paid, where the event is of a purchase or an extension of one. */
  readonly expiresAt: string | null;
  /** Whether it is refunded, null where the event is of no refund. */
  readonly refunded: boolean | null;
  /** When the event happened. */
  readonly at: string;
};

/** A purchase as the events so far told of it, its dates in milliseconds since the epoch. */
export type Purchase = {
  readonly orderNumber: string;
  readonly expiresAt: number | null;
  readonly refundedAt: number | null;
};

/** The events that say until when a purchase is paid. */
const PAID = [
  "INITIAL_PURCHASE",
  "RENEWAL",
  "NON_RENEWING_PURCHASE",
  "SUBSCRIPTION_EXTENDED",
];

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

/**
 * What a webhook's [body] says of a purchase, or null. A refund, whole or partial, is a
 * `CANCELLATION` whose price is negative, "negative for refunds", or whose reason is
 * `CUSTOMER_SUPPORT`, "Customer received a refund"; any other cancellation is none.
 */
export function saidOf(body: unknown): Said | null {
  const event = isRecord(body) ? body.event : null;
  if (!isRecord(event) || typeof event.type !== "string") return null;
  const number = orderNumber(event.transaction_id);
  const at = time(event.event_timestamp_ms);
  if (number === undefined || at === undefined) return null;
  const negative = [event.price, event.price_in_purchased_currency]
    .some((price) => typeof price === "number" && price < 0);
  const refunded = event.type === "REFUND_REVERSED"
    ? false
    : event.type === "CANCELLATION" &&
        (negative || event.cancel_reason === "CUSTOMER_SUPPORT")
    ? true
    : null;
  const expiresAt = PAID.includes(event.type)
    ? time(event.expiration_at_ms) ?? null
    : null;
  return refunded === null && expiresAt === null
    ? null
    : { orderNumber: number, expiresAt, refunded, at };
}
