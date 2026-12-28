import { studyDayEnd } from "./queue";
import type { Today } from "./read-today";
import { dayAfter } from "./study-time";

/**
 * The cards tomorrow's study day is expected to take over every deck, and their whole minutes
 * (`dayAfter`), after the answers [today] holds, with [unstarted] cards never answered. A card left
 * today counts for tomorrow. Read [today] again once a session's answers are stored.
 */
export function tomorrowOf(today: Today, unstarted: number): { cards: number; minutes: number } {
  const end = studyDayEnd(today.day.end, today.timeZone);
  const day = dayAfter(today.days, {
    due: Object.values(today.states).filter((state) => state && state.due < end).length,
    unstarted,
    dailyMinutes: today.dailyMinutes,
    model: today.model,
  });
  return { cards: day.reviews + day.fresh, minutes: day.minutes };
}
