import type { ModelCost } from "./read-admin";

/** What 말랑이 cost over a span, over the models that have a price. */
export type AssistantTotal = {
  usd: number;
  /** The model calls made, priced or not. */
  calls: number;
  /** The models used and left out of [usd] for want of a price. */
  unpriced: string[];
};

export function totalAssistant(costs: readonly ModelCost[]): AssistantTotal {
  return {
    usd: costs.reduce((sum, cost) => sum + (cost.usd ?? 0), 0),
    calls: costs.reduce((sum, cost) => sum + cost.calls, 0),
    unpriced: costs.filter((cost) => cost.usd === null && cost.calls > 0).map((cost) => cost.model),
  };
}
