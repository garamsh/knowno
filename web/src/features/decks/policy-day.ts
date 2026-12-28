/**
 * When the privacy policy that covers a report of a card a model made and a public note's subject
 * takes effect, from which the web offers the two.
 */
const policyDay = Date.parse("2027-01-04T00:00:00+09:00");

/** Whether that policy is in effect, by this clock. */
export function isPolicyInEffect(): boolean {
  return Date.now() >= policyDay;
}
