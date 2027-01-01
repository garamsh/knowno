import { describe, expect, it } from "vitest";

import { nearestStudyMinutes, nextStop, studyMinutesWords } from "../study-minutes";

describe("the study time's steps", () => {
  it("steps by 5 up to an hour, by 30 up to three, then by the hour, and stops at the ends", () => {
    expect(nextStop(55, 1)).toBe(60);
    expect(nextStop(60, 1)).toBe(90);
    expect(nextStop(180, 1)).toBe(240);
    expect(nextStop(240, 1)).toBe(300);
    expect(nextStop(90, -1)).toBe(60);
    expect(nextStop(10, -1)).toBe(10);
    expect(nextStop(1440, 1)).toBe(1440);
    // A typed time between two stops goes to the one beside it.
    expect(nextStop(85, 1)).toBe(90);
    expect(nextStop(85, -1)).toBe(60);
  });

  it("takes the nearest time that can be kept", () => {
    expect([0, 12, 13, 2000].map(nearestStudyMinutes)).toEqual([10, 10, 15, 1440]);
  });

  it("says a time in hours and minutes", () => {
    expect([10, 60, 90, 1435].map(studyMinutesWords)).toEqual([
      "10분",
      "1시간",
      "1시간 30분",
      "23시간 55분",
    ]);
  });
});
