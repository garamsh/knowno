import { describe, expect, it } from "vitest";

import { detailOf } from "../components/audit-log";
import { giftDayLabel, lastDayOf, lastGiftDay, offersNextMonth } from "../gift-terms";

/** 12:00 on 27 December 2026 in Seoul. */
const now = Date.parse("2026-12-27T03:00:00Z");

describe("a gift's last day", () => {
  it("counts Plus days after today, in Seoul whatever the hour", () => {
    const given = { kind: "plus", days: 7, plusEndsAt: null } as const;
    expect(giftDayLabel(lastGiftDay(given, now))).toBe("2027년 1월 3일");
    // 00:30 on the 28th in Seoul is still the 27th in UTC.
    expect(giftDayLabel(lastGiftDay(given, Date.parse("2026-12-27T15:30:00Z")))).toBe(
      "2027년 1월 4일",
    );
  });

  it("counts from where the Plus gifts still held end, and not from one that has ended", () => {
    // Midnight ending 3 January in Seoul.
    const held = Date.parse("2027-01-03T15:00:00Z");
    expect(giftDayLabel(lastGiftDay({ kind: "plus", days: 2, plusEndsAt: held }, now))).toBe(
      "2027년 1월 5일",
    );
    const past = Date.parse("2026-12-01T15:00:00Z");
    expect(giftDayLabel(lastGiftDay({ kind: "plus", days: 2, plusEndsAt: past }, now))).toBe(
      "2026년 12월 29일",
    );
    expect(lastDayOf(held)).toBe("2027년 1월 3일");
  });

  it("ends photos with this month, or with the next one from the 25th", () => {
    expect(giftDayLabel(lastGiftDay({ kind: "photos", nextMonth: false }, now))).toBe(
      "2026년 12월 31일",
    );
    expect(giftDayLabel(lastGiftDay({ kind: "photos", nextMonth: true }, now))).toBe(
      "2027년 1월 31일",
    );
    // 23:59 on the 24th, then 00:00 on the 25th, in Seoul.
    expect(offersNextMonth(Date.parse("2026-12-24T14:59:00Z"))).toBe(false);
    expect(offersNextMonth(Date.parse("2026-12-24T15:00:00Z"))).toBe(true);
  });
});

describe("a gift in the log", () => {
  const entry = { id: 1, at: now, adminEmail: "a@example.com", targetKind: "user", targetId: "u" };

  it("names what was given, and the day's cap a user reached", () => {
    const given = { kind: "plus", amount: 7, reason: "늦은 답" };
    expect(detailOf({ ...entry, action: "give_gift", detail: given })).toBe("플러스 7일 · 늦은 답");
    const reached = { kind: "photos", cap: 300 };
    expect(detailOf({ ...entry, action: "safety_cap_reached", detail: reached })).toBe(
      "사진 300장",
    );
  });
});
