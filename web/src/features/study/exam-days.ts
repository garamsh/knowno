const day = 86_400_000;

/** The days from [today] to [date], both `YYYY-MM-DD`. */
export function daysUntil(today: string, date: string): number {
  return Math.round((Date.parse(date) - Date.parse(today)) / day);
}

/** How far off the exam is, [days] from today, in the words of the row and of 홈. */
export function examCountdown(days: number): string {
  return days === 0 ? "오늘이 시험 날이에요" : `시험까지 ${String(days)}일`;
}
