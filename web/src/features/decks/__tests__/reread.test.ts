import { describe, expect, it } from "vitest";
import { nextMonthStart, parseRereadAllowance } from "../reread";

describe("which photos can be read again", () => {
  const row = { open: true, left_month: 3, done: ["a"], available: ["b"] };
  it("is read from the one row the service answers", () => {
    expect(parseRereadAllowance([row])).toEqual({
      leftMonth: 3,
      done: new Set(["a"]),
      available: new Set(["b"]),
    });
  });
  it.each([
    ["no row", []],
    ["one that is closed", [{ ...row, open: false }]],
    ["one with no list", [{ ...row, available: null }]],
    ["one whose count is no number", [{ ...row, left_month: "3" }]],
  ])("is none for %s", (_, rows) => {
    expect(parseRereadAllowance(rows)).toBeNull();
  });
});

describe("the month the rereads start again", () => {
  it.each([
    ["2026-12-31T14:59:00Z", "1월 1일"],
    ["2026-12-31T15:00:00Z", "2월 1일"],
    ["2026-06-10T00:00:00Z", "7월 1일"],
  ])("after %s is Seoul's %s", (now, start) => {
    expect(nextMonthStart(new Date(now))).toBe(start);
  });
});
