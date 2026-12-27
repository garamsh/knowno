/**
 * The current plan's period and remaining photos, or `unlimited` when no limit applies to the user
 * (스페셜, which every admin is on; ADR 0177), how many photos may be picked at once, and what a PDF
 * may be, null while the service takes none.
 */
export type Allowance =
  | {
      kind: "limited";
      remaining: number;
      limit: number;
      period: "day" | "month";
      pick: number;
      pdf: PdfAllowance | null;
      /** Whether the user is on 무료, whom 플러스 would give more. */
      free: boolean;
    }
  | { kind: "unlimited"; pick: number; pdf: PdfAllowance | null };

/** How many pages of a PDF may be picked at once, and how large its file may be. */
export type PdfAllowance = { pages: number; maxMb: number };

/** How many photos may be picked at once where the service does not say. */
export const defaultPick = 10;

/** How many photos can be picked now, or, [ofPdf], how many pages of a PDF. */
export function roomIn(allowance: Allowance | null, ofPdf = false): number {
  if (!allowance) return defaultPick;
  const pick = ofPdf ? (allowance.pdf?.pages ?? 0) : allowance.pick;
  return allowance.kind === "limited" ? Math.min(pick, allowance.remaining) : pick;
}

/** How many pages of a PDF can be picked and are left, in a line; null where it is not known. */
export function describePages(allowance: Allowance | null): string | null {
  if (!allowance?.pdf) return null;
  const { pages } = allowance.pdf;
  const pick = pages === 1 ? "1쪽을 고를 수 있어요" : `한 번에 ${String(pages)}쪽까지`;
  if (allowance.kind === "unlimited") return pick;
  const { remaining, limit, period } = allowance;
  const left = `${String(remaining)}${limit === 1 ? "번" : "쪽"} 남았어요`;
  return `${pick}, ${period === "day" ? "오늘" : "이번 달"} ${left}`;
}

/** What is left, in a line; null where it is not known. */
export function describeAllowance(allowance: Allowance | null): string | null {
  if (!allowance) return null;
  const pick = `한 번에 ${String(allowance.pick)}장까지`;
  if (allowance.kind === "unlimited") return pick;
  const { remaining, limit, period } = allowance;
  const when = period === "day" ? "오늘" : "이번 달";
  if (allowance.pick > 1 && limit > 1) return `${pick}, ${when} ${String(remaining)}장 남았어요`;
  const turns = `${when} ${String(remaining)}번 남았어요`;
  return allowance.pick === 1 && remaining > 1 ? `한 번에 1장, ${turns}` : turns;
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
