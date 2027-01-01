import type { DueCounts } from "./daily-goal";
import { type Pace, sessionMinutes } from "./study-time";

// The day counted from the study time the user picked (ADR 0381), as
// app/lib/study/src/time_goal.dart counts it. No server or database is read here, so a client
// component may call it on every press.

/** The fewest and most minutes a user picks, and the step between two picks. */
export const minStudyMinutes = 10;
export const maxStudyMinutes = 24 * 60;
export const studyMinutesStep = 5;

/** The minutes of a user who picked none. */
export const defaultStudyMinutes = minStudyMinutes;

/** What a day is counted from: its reviews as it stood when it started, the cards never answered,
 * and the user's pace. Plain data, so a server component may pass it to a client one. */
export type TimeBasis = { due: DueCounts; unstarted: number; pace: Pace };

/**
 * The day a picked time makes: its reviews and new cards, the whole minutes they take, and whether
 * the reviews alone take more than the picked time, so the goal is longer than it.
 */
export type TimeDay = { reviews: number; fresh: number; minutes: number; stretched: boolean };

/** What a picked time would hold: its cards, and whether a longer time would hold no more. */
export type TimePreview = { cards: number; all: boolean };

/** Which way the app asks the user to change the picked time, and to how many minutes. */
export type TimeAsk = { way: "up" | "down"; minutes: number };

/** A past day the user studied: the distinct cards answered in it, and its stored goal. */
export type AskDay = { cards: number; goal: number; met: boolean };

/** Today as the picked time stands for it, for a user whose day is counted from it. */
export type DayTime = {
  chosen: number;
  stretched: boolean;
  basis: TimeBasis;
  ask: TimeAsk | null;
};

/**
 * The most reviews a day of [minutes] grows to: those of twice the time, of two hours more, or of a
 * day, whichever is least, and never fewer than the time itself holds.
 */
export function reviewLimitOf(minutes: number, pace: Pace): number {
  const longest = Math.min(2 * minutes, minutes + 120, maxStudyMinutes);
  return Math.max(reviewsIn(minutes, pace), Math.floor((longest * 60_000) / pace.reviewMs));
}

/** The day [minutes] make of [basis]. */
export function timeDayOf(minutes: number, { due, unstarted, pace }: TimeBasis): TimeDay {
  const limit = reviewLimitOf(minutes, pace);
  const keepsUp = Math.ceil((2 * due.week + due.overdue) / 14);
  const reviews =
    due.today <= limit ? due.today : Math.min(limit, Math.max(reviewsIn(minutes, pace), keepsUp));
  const left = minutes * 60_000 - due.today * pace.reviewMs;
  const fresh = Math.min(unstarted, Math.max(0, Math.floor(left / pace.firstMs)));
  return {
    reviews,
    fresh,
    minutes: sessionMinutes(reviews, fresh, pace),
    stretched: reviews * pace.reviewMs > minutes * 60_000,
  };
}

export function timePreviewOf(minutes: number, basis: TimeBasis): TimePreview {
  const { reviews, fresh } = timeDayOf(minutes, basis);
  const most = timeDayOf(maxStudyMinutes, basis);
  return { cards: reviews + fresh, all: reviews + fresh === most.reviews + most.fresh };
}

/**
 * What to ask a user whose picked time is [chosen], from [days], the days studied since it was
 * picked and before today, oldest first; the reviews [due] today; and the most a day of the time
 * grows to, [limit]. A longer time is asked about where 5 of the last 7 days answered 1.5 times
 * their goal or more, or, after more than 7 days, today's reviews pass the limit; a shorter one,
 * of 20 minutes or more, where 7 of the last 14 missed their goal, and then no longer one.
 */
export function timeAskOf(
  chosen: number,
  days: readonly AskDay[],
  { due, limit }: { due: number; limit: number },
): TimeAsk | null {
  const missed = days.slice(-14).filter((day) => !day.met).length;
  if (chosen >= 20 && missed >= 7) {
    return { way: "down", minutes: Math.max(minStudyMinutes, chosen - 10) };
  }
  const over = days.slice(-7).filter((day) => day.cards * 2 >= day.goal * 3).length;
  if (chosen < maxStudyMinutes && (over >= 5 || (days.length > 7 && due > limit))) {
    return { way: "up", minutes: Math.min(maxStudyMinutes, chosen + 10) };
  }
  return null;
}

/** The reviews [minutes] hold at [pace], one at the least. */
function reviewsIn(minutes: number, pace: Pace): number {
  return Math.max(1, Math.floor((minutes * 60_000) / pace.reviewMs));
}
