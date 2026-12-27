/** [time] as its date and minute in [timeZone], as "2026.10.19 14:03". */
export function formatTime(time: number, timeZone: string): string {
  return new Intl.DateTimeFormat("sv-SE", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  })
    .format(time)
    .replaceAll("-", ".");
}

/** [time] as its date in [timeZone], as "2026.10.19". */
export function formatDate(time: number, timeZone: string): string {
  return new Intl.DateTimeFormat("sv-SE", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  })
    .format(time)
    .replaceAll("-", ".");
}

/** Dollars with four decimals, as "$0.0540". */
export function usd(value: number): string {
  return `$${value.toFixed(4)}`;
}

/** [time] as "12.27", with the year before it, "25.12.27", where it is not [now]'s. */
export function shortDate(time: number, timeZone: string, now = Date.now()): string {
  const date = formatDate(time, timeZone);
  const day = `${date.slice(5, 7)}.${date.slice(8, 10)}`;
  return date.slice(0, 4) === formatDate(now, timeZone).slice(0, 4)
    ? day
    : `${date.slice(2, 4)}.${day}`;
}

/** [time] as its [shortDate] and minute, "12.27 07:40". */
export function shortTime(time: number, timeZone: string): string {
  return `${shortDate(time, timeZone)} ${formatTime(time, timeZone).slice(11)}`;
}

/** [time]'s day as "오늘" or "어제", and any other as its [shortDate]. */
export function recentDay(time: number, timeZone: string, now = Date.now()): string {
  const date = formatDate(time, timeZone);
  if (date === formatDate(now, timeZone)) return "오늘";
  if (date === formatDate(now - 86_400_000, timeZone)) return "어제";
  return shortDate(time, timeZone, now);
}
