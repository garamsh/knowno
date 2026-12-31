import type { ActivityDay } from "./read-admin";

/** A figure of a span against the same figure of the span before. */
export type SpanPair = { current: number; previous: number };

/** New users of a span and the daily average who studied, each against the span before. */
export type SpanActivity = { newUsers: SpanPair; studiedDaily: SpanPair };

/**
 * The last [span] study days of [days], which are oldest first, against the [span] before. A user
 * is counted once on each day they studied, and the average is over the span's days.
 */
export function summarizeActivity(days: readonly ActivityDay[], span: number): SpanActivity {
  const sum = (of: readonly ActivityDay[], figure: (day: ActivityDay) => number) =>
    of.reduce((total, day) => total + figure(day), 0);
  const current = days.slice(-span);
  const previous = days.slice(-2 * span, -span);
  return {
    newUsers: {
      current: sum(current, (day) => day.newUsers),
      previous: sum(previous, (day) => day.newUsers),
    },
    studiedDaily: {
      current: sum(current, (day) => day.studied) / span,
      previous: sum(previous, (day) => day.studied) / span,
    },
  };
}
