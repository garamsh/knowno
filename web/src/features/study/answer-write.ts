import type { CardId } from "@/features/decks";

import type { CountedToday } from "./study-days";
import type { DayGoal } from "./study-goals";

/** The app's two answers: "안다" and "모른다". */
export type Answer = "know" | "dontKnow";

/** An answer given in this session, as stored. Times are milliseconds since the epoch. */
export type SessionReview = {
  id: string;
  answer: Answer;
  reviewedAt: number;
  /** How long the card was on screen before the answer. */
  durationMs: number;
  /** Drawn once when the answer was given, and kept when it is toggled. */
  fuzzFactor: number;
};

/**
 * What the server is asked to store for one answer or toggle: its card, and its review as it
 * stands, edited at [editedAt]. The server computes the card's memory (ADR 0287). With it goes the
 * day's goal as the write leaves it, none on a day whose goal is not kept (ADR 0331). With
 * [dayOver], the day the session opened in was over by then, so the server counts the day the write is
 * made in and answers with the streak then.
 */
export type AnswerWrite = {
  cardId: CardId;
  review: SessionReview;
  change: "answer" | "toggle";
  editedAt: number;
  goal?: DayGoal;
  dayOver?: boolean;
};

/**
 * Whether a write reached the server: once stored, the server's time then, and after the day the
 * session opened in the streak, its week and what
 * today has left as 홈 shows them, where they could be counted; when not, the sentence the user reads.
 */
export type WriteResult =
  { saved: true; savedAt: number; days?: CountedToday } | { saved: false; message: string };

/** Why a write did not reach the server, as the user is told. */
export const writeFailureMessages = {
  unreachable: "응답을 저장하지 못했어요. 연결을 확인하고 다시 시도해 주세요.",
  rejected: "로그인이 끝나 응답을 저장하지 못했어요. 다시 로그인한 뒤 다시 시도해 주세요.",
  failed: "서버가 응답을 받지 않았어요. 잠시 후 다시 시도해 주세요.",
} as const;
