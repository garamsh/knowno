import { describe, expect, it } from "vitest";

import { studyDateOf, studyDates, studyDayStart } from "../queue";

const quarter = 15 * 60_000;
const hour = 3_600_000;

describe("dating instants by the study days worked out once", () => {
  // Each range holds a change of clocks, but Seoul's and Kathmandu's, which have none.
  it.each([
    ["Asia/Seoul", "2027-01-01T00:00:00Z"],
    ["Asia/Kathmandu", "2027-01-01T00:00:00Z"],
    ["America/New_York", "2027-03-12T00:00:00Z"],
    ["America/New_York", "2027-11-05T00:00:00Z"],
    ["Europe/London", "2027-03-26T00:00:00Z"],
    ["Europe/London", "2027-10-29T00:00:00Z"],
    ["Australia/Lord_Howe", "2027-04-02T00:00:00Z"],
    ["America/Santiago", "2027-04-02T00:00:00Z"],
  ])("gives %s around %s the date each instant gives alone", (timeZone, from) => {
    const first = Date.parse(from);
    // Every quarter hour of five days, the second each side of it, out of order.
    const instants = Array.from({ length: 5 * 96 }, (_, index) => first + index * quarter)
      .flatMap((instant) => [instant - 1000, instant, instant + 1000])
      .sort((a, b) => ((a / 1000) % 97) - ((b / 1000) % 97));
    const dateOf = studyDates(timeZone);

    expect(instants.map((instant) => dateOf(instant))).toEqual(
      instants.map((instant) =>
        Date.parse(studyDateOf(studyDayStart(instant, timeZone), timeZone)),
      ),
    );
  });

  it("turns the date at 04:00, not before it", () => {
    const dateOf = studyDates("America/New_York");
    const four = Date.parse("2027-03-14T04:00:00-04:00");

    expect(dateOf(four - 1)).toBe(Date.parse("2027-03-13"));
    expect(dateOf(four)).toBe(Date.parse("2027-03-14"));
    expect(dateOf(four + 23 * hour)).toBe(Date.parse("2027-03-14"));
  });
});
