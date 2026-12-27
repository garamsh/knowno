import { render, screen } from "@testing-library/react";
import { createRef } from "react";
import { describe, expect, it, vi } from "vitest";

import { FinishView } from "../components/finish-view";

vi.mock("../read-tomorrow", () => ({ readTomorrow: vi.fn() }));

describe("FinishView", () => {
  it.each([
    [0, "2장, 1분도 안 걸렸어요"],
    [59_999, "2장, 1분도 안 걸렸어요"],
    [60_000, "2장, 1분 걸렸어요"],
    [60_001, "2장, 2분 걸렸어요"],
  ])("after %i ms reads %s", (timeSpentMs, line) => {
    render(
      <FinishView
        finish={{
          kind: "extra",
          cards: 2,
          timeSpentMs,
          streak: 0,
          week: [],
          left: { cards: 0, minutes: 0 },
        }}
        saved
        back="/"
        every="/study"
        exit={vi.fn()}
        doneLink={createRef()}
      >
        {null}
      </FinishView>,
    );
    expect(screen.getByText(line)).toBeVisible();
  });
});
