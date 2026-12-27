import { describe, expect, it } from "vitest";
import { parseRereadAllowance } from "../reread";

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
