import { describe, expect, it } from "vitest";

import type { CardId } from "@/features/decks";

import {
  bestStreak,
  heatLevel,
  type RecordAnswer,
  recordDays,
  studyDayCounts,
} from "../stats";

// The fixed histories of app/test/study/stats_test.dart, with the same instants and figures, so
// both clients count the study days and streaks alike.

/** 09:00 UTC on Wednesday 14 October, five hours into the study day. */
const now = Date.UTC(2026, 9, 14, 9);

const at = (month: number, date: number, hour = 9, minute = 0) =>
  Date.UTC(2026, month - 1, date, hour, minute);

function answer(card: string, know: boolean, reviewedAt: number): RecordAnswer {
  return { cardId: card as CardId, know, reviewedAt };
}

describe("the study days", () => {
  it("count the distinct cards answered on each of the last 84 study days, from 04:00 in the device's zone", () => {
    // Seoul's 04:00 on 14 October is 19:00 UTC on 13 October.
    const days = recordDays(
      [
        answer("a", true, at(10, 13, 18, 59)),
        answer("a", true, at(10, 13, 19)),
        // The same card twice in a day is one card.
        answer("a", false, at(10, 13, 20)),
        answer("b", true, at(10, 13, 21)),
        // 03:59 on 23 July in Seoul ends 22 July's study day, outside the twelve weeks; 04:00
        // starts the first of the 84 days.
        answer("c", true, at(7, 22, 18, 59)),
        answer("d", true, at(7, 22, 19)),
      ],
      "Asia/Seoul",
    );
    const counts = studyDayCounts(days, now, "Asia/Seoul");

    expect(counts).toHaveLength(84);
    expect(counts[0]).toEqual({ date: Date.UTC(2026, 6, 23), cards: 1 });
    expect(counts[82]).toEqual({ date: Date.UTC(2026, 9, 13), cards: 1 });
    expect(counts[83]).toEqual({ date: Date.UTC(2026, 9, 14), cards: 2 });
    expect(counts.reduce((sum, entry) => sum + entry.cards, 0)).toBe(4);
  });

  it("level a cell 0 without a card, then 1 to 3 by the third of the busiest day it falls in", () => {
    expect([0, 1, 4, 5, 8, 9, 12].map((cards) => heatLevel(cards, 12))).toEqual([
      0, 1, 1, 2, 2, 3, 3,
    ]);
    expect(heatLevel(1, 1)).toBe(3);
  });

  it("give the best streak as the longest run of study days with an answer, from 04:00", () => {
    const best = bestStreak(
      [
        at(10, 1),
        at(10, 2),
        at(10, 3),
        // 03:59 on 5 October ends 4 October's study day: a fourth day in a row.
        at(10, 5, 3, 59),
        // Control: after a gap, a run of two.
        at(10, 9, 4),
        at(10, 10),
      ],
      "UTC",
    );

    expect(best).toBe(4);
    expect(bestStreak([], "UTC")).toBe(0);
  });
});
