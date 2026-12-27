import { field } from "@/supabase/row";

import { isOtherUser } from "./import-owner";
import { answersTo, parsePart, type PhotoAnswer, type PhotoPart } from "./extract-photo";

/** Which photos the user may have read again, each named by the set of its cards. */
export type RereadAllowance = {
  /** How many more this month; null for no month's limit. */
  leftMonth: number | null;
  done: ReadonlySet<string>;
  available: ReadonlySet<string>;
};

/** Why a photo was not read again. */
export type RereadFailure =
  "passing" | "signIn" | "suspended" | "expired" | "noCards" | "monthUsed" | "dayUsed" | "refused";

/** The allowance `reread_allowance()`'s [rows] hold; null, for not open, for anything else. */
export function parseRereadAllowance(rows: unknown): RereadAllowance | null {
  const row: unknown = Array.isArray(rows) && rows.length === 1 ? rows[0] : null;
  const leftMonth = field(row, "left_month");
  const done = setsIn(field(row, "done"));
  const available = setsIn(field(row, "available"));
  if (field(row, "open") !== true || !done || !available) return null;
  if (leftMonth !== null && typeof leftMonth !== "number") return null;
  return { leftMonth, done, available };
}

function setsIn(value: unknown): Set<string> | null {
  if (!Array.isArray(value)) return null;
  return new Set(value.filter((set): set is string => typeof set === "string"));
}

/**
 * Reads the photo of [upload], byte for byte what the cards of [set] were made of, again from its
 * start for [owner]'s import, and answers its new cards or why there are none, `otherUser` once the
 * browser is signed in as another; null once stopped through [signal].
 */
export async function rereadPhoto(
  upload: File,
  set: string,
  owner: string,
  signal: AbortSignal,
): Promise<PhotoPart | { failure: RereadFailure } | "otherUser" | null> {
  for await (const answer of answersTo(`/api/photo-cards?reread=${set}`, upload, owner, signal)) {
    if ("status" in answer && isOtherUser(answer.status, answer.body)) return "otherUser";
    const part = "lost" in answer || answer.status !== 200 ? null : parsePart(answer.body, false);
    return part ?? { failure: failureOf(answer) };
  }
  return null;
}

function failureOf(answer: PhotoAnswer): RereadFailure {
  if ("lost" in answer) return "passing";
  const { status, body } = answer;
  if (status === 401) return "signIn";
  const known: Record<string, RereadFailure> = {
    "403 suspended": "suspended",
    "403 not_open": "refused",
    "404 set_not_found": "refused",
    "409 other_photo": "refused",
    "409 reread_done": "refused",
    "410 reread_expired": "expired",
    "422 no_cards": "noCards",
    "429 reread_limit": field(body, "period") === "day" ? "dayUsed" : "monthUsed",
    "429 month_limit": "refused",
  };
  return known[`${String(status)} ${String(field(body, "error"))}`] ?? "passing";
}

/** The message a user reads for [failure]; the cards there are stay whatever it is. */
export function describeRereadFailure(failure: RereadFailure): string {
  switch (failure) {
    case "passing":
      return "지금은 다시 읽지 못했어요";
    case "signIn":
      return "로그인이 필요해요\n설정에서 다시 로그인해 주세요";
    case "suspended":
      return "이 계정은 이용이 정지됐어요\n문의는 sauce@garam.sh로 보내 주세요";
    case "expired":
      return "만든 지 하루가 지난 카드라 다시 읽을 수 없어요";
    case "noCards":
      return "다시 읽었지만 배울 내용을 찾지 못했어요";
    case "monthUsed":
      return "이번 달 다시 읽기를 다 썼어요";
    case "dayUsed":
      return "오늘 다시 읽기를 다 썼어요";
    case "refused":
      return "이 사진은 다시 읽을 수 없어요";
  }
}

/** The day the month's rereads start again after [now], as the service counts months: in Seoul. */
export function nextMonthStart(now: Date): string {
  const month = Number(
    new Intl.DateTimeFormat("en", { month: "numeric", timeZone: "Asia/Seoul" }).format(now),
  );
  return `${String((month % 12) + 1)}월 1일`;
}
