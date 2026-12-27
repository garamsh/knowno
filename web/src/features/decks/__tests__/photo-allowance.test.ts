import { describe, expect, it } from "vitest";
import {
  type Allowance,
  describeAllowance,
  describePages,
  describeUsedUp,
  nextMonthStart,
  roomIn,
} from "../photo-allowance";

const plus: Allowance = {
  kind: "limited",
  remaining: 96,
  limit: 100,
  period: "month",
  pick: 10,
  pdf: { pages: 20, maxMb: 20 },
  free: false,
} as const satisfies Allowance;
const free: Allowance = {
  ...plus,
  pdf: { pages: 1, maxMb: 10 },
  remaining: 1,
  limit: 1,
  pick: 1,
  free: true,
};
const now = new Date("2026-12-27T00:00:00Z");

describe("what is left of the photos", () => {
  it.each([
    ["플러스", plus, 10, "한 번에 10장까지, 이번 달 96장 남았어요"],
    ["플러스 near its end", { ...plus, remaining: 4 }, 4, "한 번에 10장까지, 이번 달 4장 남았어요"],
    ["무료", free, 1, "이번 달 1번 남았어요"],
    ["one at once", { ...free, remaining: 9, limit: 10 }, 1, "한 번에 1장, 이번 달 9번 남았어요"],
    ["one at once, one left", { ...free, limit: 10 }, 1, "이번 달 1번 남았어요"],
    ["a day's limit", { ...plus, period: "day" }, 10, "한 번에 10장까지, 오늘 96장 남았어요"],
    ["no limit", { kind: "unlimited", pick: 10, pdf: null }, 10, "한 번에 10장까지"],
    ["an allowance that could not be read", null, 10, null],
  ] as [string, Allowance | null, number, string | null][])(
    "of %s is said, and bounds how many are picked",
    (_, allowance, room, line) => {
      expect(roomIn(allowance)).toBe(room);
      expect(describeAllowance(allowance)).toBe(line);
      expect(describeUsedUp(allowance, now)).toBeNull();
    },
  );
  it.each([
    ["플러스", plus, 20, "한 번에 20쪽까지, 이번 달 96쪽 남았어요"],
    ["플러스 near its end", { ...plus, remaining: 4 }, 4, "한 번에 20쪽까지, 이번 달 4쪽 남았어요"],
    ["무료", free, 1, "1쪽을 고를 수 있어요, 이번 달 1번 남았어요"],
    ["no limit", { kind: "unlimited", pick: 10, pdf: plus.pdf }, 20, "한 번에 20쪽까지"],
    ["a service that takes no PDF", { ...plus, pdf: null }, 0, null],
  ] as [string, Allowance, number, string | null][])(
    "of %s is said for a PDF's pages, and bounds how many are picked",
    (_, allowance, room, line) => {
      expect(roomIn(allowance, true)).toBe(room);
      expect(describePages(allowance)).toBe(line);
    },
  );
  it.each([
    [{ ...free, remaining: 0 }, "이번 달 무료를 다 썼어요", "1월 1일에 다시 쓸 수 있어요"],
    [{ ...plus, remaining: 0 }, "이번 달 100장을 다 썼어요", "1월 1일에 다시 쓸 수 있어요"],
    [{ ...plus, remaining: 0, period: "day" }, "오늘 100장을 다 썼어요", "내일 다시 쓸 수 있어요"],
  ] as [Allowance, string, string][])(
    "used up is said with when it starts again",
    (allowance, title, body) => {
      expect(describeUsedUp(allowance, now)).toEqual({ title, body });
    },
  );
});

describe("the month photos are counted again", () => {
  it.each([
    ["2026-12-31T14:59:00Z", "1월 1일"],
    ["2026-12-31T15:00:00Z", "2월 1일"],
    ["2026-06-10T00:00:00Z", "7월 1일"],
  ])("after %s is Seoul's %s", (now, start) => {
    expect(nextMonthStart(new Date(now))).toBe(start);
  });
});
