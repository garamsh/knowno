import { render, screen } from "@testing-library/react";
import { createRef } from "react";
import { describe, expect, it, vi } from "vitest";

import { FinishView } from "../components/finish-view";
import type { SessionFinish } from "../session";

vi.mock("../read-tomorrow", () => ({ readTomorrow: vi.fn() }));

function show(finish: Partial<SessionFinish>) {
  render(
    <FinishView
      finish={{
        kind: "extra",
        cards: 2,
        timeSpentMs: 0,
        days: { streak: 0, week: [], grass: 0, grew: false },
        left: { cards: 0, minutes: 0 },
        ...finish,
      }}
      saved={false}
      back="/"
      every="/study"
      exit={vi.fn()}
      doneLink={createRef()}
    >
      {null}
    </FinishView>,
  );
}

describe("FinishView", () => {
  it.each([
    [0, "2장, 1분도 안 걸렸어요"],
    [59_999, "2장, 1분도 안 걸렸어요"],
    [60_000, "2장, 1분 걸렸어요"],
    [60_001, "2장, 2분 걸렸어요"],
  ])("after %i ms reads %s", (timeSpentMs, line) => {
    show({ timeSpentMs });
    expect(screen.getByText(line)).toBeVisible();
  });

  it.each([
    ["goal", true, 1],
    // A full grass grows no more.
    ["goal", false, 0],
    ["extra", true, 0],
    ["decks", true, 0],
  ] as const)("after %s, the grass grown %s, says so %i times", (kind, grew, times) => {
    show({ kind, days: { streak: 0, week: [], grass: 0, grew } });
    expect(screen.queryAllByText("오늘만큼 풀이 자랐어요")).toHaveLength(times);
  });
});
