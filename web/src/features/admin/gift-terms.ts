/**
 * What `admin_give_gift` takes, and the last day a gift would run to (ADR 0308). The server counts
 * gifts' days in Seoul, whatever zone the admin is in.
 */

export type GiftKind = "plus" | "photos";

export const giftLimits: Record<GiftKind, number> = { plus: 31, photos: 200 };

/** What the gift form says when an attempt got no answer, so the gift may have been given. */
export const giftUnanswered =
  "지급됐는지 알 수 없어요. 페이지를 새로 고쳐 지급 목록을 먼저 확인해 주세요.";

/** The day of the month from which photos can run to the end of the next one. */
const nextMonthFrom = 25;

const day = 24 * 60 * 60 * 1000;

/** [time]'s date in Seoul as midnight UTC, so that days and months are counted without a zone. */
function seoulDate(time: number): Date {
  const date = new Intl.DateTimeFormat("sv-SE", { timeZone: "Asia/Seoul" }).format(time);
  return new Date(`${date}T00:00:00Z`);
}

export function offersNextMonth(now: number): boolean {
  return seoulDate(now).getUTCDate() >= nextMonthFrom;
}

/**
 * The last day of a gift given at [now], as midnight UTC of that date: [days] days after today for
 * Plus, or [days] days from where the Plus gifts the user still holds end, [plusEndsAt]; the end of
 * this month, or of the next, for photos.
 */
export function lastGiftDay(
  given:
    | { kind: "plus"; days: number; plusEndsAt: number | null }
    | { kind: "photos"; nextMonth: boolean },
  now: number,
): Date {
  const today = seoulDate(now);
  if (given.kind === "photos") {
    const months = given.nextMonth ? 2 : 1;
    return new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() + months, 0));
  }
  // A gift that follows another starts at a Seoul midnight, so its first day is one of its days.
  if (given.plusEndsAt !== null && given.plusEndsAt > now) {
    return new Date(seoulDate(given.plusEndsAt).getTime() + (given.days - 1) * day);
  }
  return new Date(today.getTime() + given.days * day);
}

/** A date [lastGiftDay] answered, as "2027년 1월 3일". */
export function giftDayLabel(date: Date): string {
  return `${String(date.getUTCFullYear())}년 ${String(date.getUTCMonth() + 1)}월 ${String(date.getUTCDate())}일`;
}

/** The last day of a gift ending at [endsAt], a Seoul midnight, as "2027년 1월 3일". */
export function lastDayOf(endsAt: number): string {
  return giftDayLabel(seoulDate(endsAt - 1));
}

/** A gift's amount in words: "플러스 7일" or "사진 10장". */
export function giftLabel(kind: GiftKind, amount: number): string {
  return kind === "plus" ? `플러스 ${String(amount)}일` : `사진 ${String(amount)}장`;
}
