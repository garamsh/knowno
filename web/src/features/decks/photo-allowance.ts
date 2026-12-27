/**
 * The current plan's period and remaining photos, or `unlimited` when no limit applies to the user
 * (스페셜, which every admin is on; ADR 0177), and how many photos may be picked at once.
 */
export type Allowance =
  | {
      kind: "limited";
      remaining: number;
      limit: number;
      period: "day" | "month";
      pick: number;
      /** Whether the user is on 무료, whom 플러스 would give more. */
      free: boolean;
    }
  | { kind: "unlimited"; pick: number };

/** How many photos may be picked at once where the service does not say. */
export const defaultPick = 10;

/** How many photos can be picked now. */
export function roomIn(allowance: Allowance | null): number {
  if (!allowance) return defaultPick;
  return allowance.kind === "limited"
    ? Math.min(allowance.pick, allowance.remaining)
    : allowance.pick;
}

/** What is left, in a line; null where it is not known. */
export function describeAllowance(allowance: Allowance | null): string | null {
  if (!allowance) return null;
  const pick = `한 번에 ${String(allowance.pick)}장까지`;
  if (allowance.kind === "unlimited") return pick;
  const { remaining, limit, period } = allowance;
  const when = period === "day" ? "오늘" : "이번 달";
  return allowance.pick === 1 || limit === 1
    ? `${when} ${String(remaining)}번 남았어요`
    : `${pick}, ${when} ${String(remaining)}장 남았어요`;
}

/** That none is left, and from when some are again; null while some are or it is not known. */
export function describeUsedUp(
  allowance: Allowance | null,
  now: Date,
): { title: string; body: string } | null {
  if (allowance?.kind !== "limited" || allowance.remaining > 0) return null;
  const day = allowance.period === "day";
  return {
    title: `${day ? "오늘" : "이번 달"} ${allowance.free ? "무료를" : `${String(allowance.limit)}장을`} 다 썼어요`,
    body: `${day ? "내일" : `${nextMonthStart(now)}에`} 다시 쓸 수 있어요`,
  };
}

/** The first day of the month after [now], as the service counts months: in Seoul. */
export function nextMonthStart(now: Date): string {
  const month = Number(
    new Intl.DateTimeFormat("en", { month: "numeric", timeZone: "Asia/Seoul" }).format(now),
  );
  return `${String((month % 12) + 1)}월 1일`;
}
