/** Why a photo gave no cards: the phone's `PhotoImportFailure` kinds the web can meet. */
export type PhotoFailure =
  | { kind: "offline" }
  | { kind: "refused" }
  /** [unread] where the photo holds writing that could not be read. */
  | { kind: "noCards"; unread?: true }
  | { kind: "suspended" }
  | { kind: "unavailable" }
  | { kind: "limit"; limit: number; period: "day" | "month" }
  | { kind: "model" }
  | { kind: "signIn" }
  | { kind: "service" }
  | { kind: "unreadable" };

/** Before a space, where a line breaks first when it does not fit: a zero-width space. */
export const clauseBreak = "\u200b";

/** What to do about writing not read, where nothing on the screen writes a card. */
export function describeRetake(ofPdf: boolean): string {
  return ofPdf
    ? "글씨가 또렷하게 보이는 쪽을 골라 보세요"
    : "글씨가 또렷하게 보이게 다시 찍어 보세요";
}

/**
 * The message a user reads for [failure], the phone's `app_ko.arb` text for each kind, of a page of
 * a PDF where [ofPdf].
 */
export function describeFailure(failure: PhotoFailure, ofPdf = false): string {
  switch (failure.kind) {
    case "offline":
      return "인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.";
    case "refused":
      return ofPdf
        ? "이 쪽은 보낼 수 없어요. 다른 쪽을 골라 주세요."
        : "이 사진은 보낼 수 없어요. 다시 찍거나 다른 사진을 골라 주세요.";
    case "noCards":
      if (failure.unread)
        return ofPdf
          ? `글씨가 또렷하게 보이는 쪽을 고르거나${clauseBreak} 카드를 직접 적어 보세요`
          : `글씨가 또렷하게 보이게 다시 찍거나${clauseBreak} 카드를 직접 적어 보세요`;
      return ofPdf
        ? "글씨가 잘 보이는 쪽으로 골라 주세요"
        : "카드를 찾지 못했어요. 더 밝고 반듯하게 찍어 보세요.";
    case "suspended":
      return "이 계정은 이용이 정지됐어요. 문의는 sauce@garam.sh로 보내 주세요.";
    case "unavailable":
      return `지금은 ${ofPdf ? "PDF로" : "사진으로"} 카드를 만들 수 없어요. 직접 입력이나 엑셀·CSV로 추가해 주세요.`;
    case "limit":
      return failure.period === "day"
        ? `오늘 ${String(failure.limit)}장을 다 썼어요. 내일 다시 쓸 수 있어요.`
        : `이번 달 ${String(failure.limit)}장을 다 썼어요. 다음 달 1일에 다시 쓸 수 있어요.`;
    case "model":
      return "카드를 읽지 못했어요. 잠시 후 다시 시도해 주세요.";
    case "signIn":
      return "로그인이 필요해요. 설정에서 다시 로그인해 주세요.";
    case "service":
      return `지금은 ${ofPdf ? "PDF로" : "사진으로"} 카드를 만들 수 없어요. 잠시 후 다시 시도해 주세요.`;
    case "unreadable":
      // The browser decodes the photo; the formats every browser decodes are named (#506).
      return "이 사진을 읽을 수 없어요. JPEG, PNG, WebP 사진을 골라 주세요.";
  }
}

/** Whether sending the same photo again can succeed, as the phone's `isRetryable`. */
export function isRetryable(failure: PhotoFailure): boolean {
  return failure.kind === "offline" || failure.kind === "model" || failure.kind === "service";
}

/** Whether a new photo can succeed where this one failed, as the phone's `isRetakeable`. */
export function isRetakeable(failure: PhotoFailure): boolean {
  return (
    failure.kind !== "limit" &&
    failure.kind !== "signIn" &&
    failure.kind !== "suspended" &&
    failure.kind !== "unavailable"
  );
}

/** That a photo that failed did not count. */
export const notCounted = "횟수는 쓰지 않았어요";

/**
 * Why no card was made, as a title and what to do; that a try cost nothing goes with it where the
 * user could think it did and the service [uncounted] it. [ofPdf] tells pages of a PDF from photos,
 * and [unread], that they were not read, is the title where that is the reason.
 */
export function describeNoCards(
  failure: PhotoFailure,
  { ofPdf, uncounted, unread }: { ofPdf: boolean; uncounted: boolean; unread: string },
): { title: string; body: string } {
  const free = uncounted ? `\n${notCounted}` : "";
  switch (failure.kind) {
    case "noCards":
      // There was something to learn, so it is the photo that was not read.
      if (failure.unread)
        return { title: unread, body: `${describeFailure(failure, ofPdf)}${free}` };
      return {
        title: "배울 내용을 찾지 못했어요",
        body: `글씨가 잘 보이는 ${ofPdf ? "쪽으로" : "사진으로"} 골라 주세요${free}`,
      };
    case "model":
    case "service":
      return {
        title: "카드를 만들지 못했어요",
        body: `잠시 뒤에 다시 해 주세요${free}`,
      };
    case "unreadable":
      return { title: "사진을 가져오지 못했어요", body: describeFailure(failure, ofPdf) };
    default:
      return { title: "카드를 만들지 못했어요", body: describeFailure(failure, ofPdf) };
  }
}

/** The reasons no other photo can be read either, the one that lasts longest first. */
const lasting = ["suspended", "signIn", "unavailable", "limit"] as const;

/**
 * The one reason to tell of [failures]: the one they share, else one that holds for every photo,
 * else that the reading failed where one can be sent again, else what another photo mends.
 */
export function sharedFailure(failures: PhotoFailure[]): PhotoFailure {
  const [first] = failures;
  if (first && failures.every(({ kind }) => kind === first.kind))
    // Writing not read is the reason only where it is each photo's.
    return failures.find((failure) => failure.kind === "noCards" && !failure.unread) ?? first;
  for (const kind of lasting) {
    const one = failures.find((failure) => failure.kind === kind);
    if (one) return one;
  }
  return { kind: failures.some(isRetryable) ? "model" : "noCards" };
}
