import { act, fireEvent, render, screen } from "@testing-library/react";
import { Activity, createRef } from "react";
import { describe, expect, it, vi } from "vitest";

import { FinishView } from "../components/finish-view";
import type { SessionFinish } from "../session";

const view = (finish: Partial<SessionFinish>) => (
  <FinishView
    finish={{
      cards: 2,
      timeSpentMs: 0,
      met: false,
      days: { streak: 0, week: [], grass: 0, grew: false },
      metFrom: null,
      ...finish,
    }}
    back="/"
    exit={vi.fn()}
    doneLink={createRef()}
  >
    {null}
  </FinishView>
);

const show = (finish: Partial<SessionFinish>) => render(view(finish));

describe("FinishView", () => {
  it.each([
    [0, "1분도 안 걸렸어요"],
    [59_999, "1분도 안 걸렸어요"],
    [60_000, "1분 걸렸어요"],
    [60_001, "2분 걸렸어요"],
  ])("after %i ms reads %s", (timeSpentMs, line) => {
    show({ timeSpentMs });
    expect(screen.getByText(line)).toBeVisible();
  });

  it.each([
    [true, "2장 공부했어요!"],
    [false, "2장 공부했어요"],
  ])("with the day met %s, is headed %s, over 완료 alone", (isMet, title) => {
    show({ met: isMet });
    expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent(title, {
      normalizeWhitespace: true,
    });
    expect(screen.getAllByRole("link").map((link) => link.textContent)).toEqual(["완료"]);
  });

  it.each([
    [true, true, 1],
    // A full grass grows no more.
    [true, false, 0],
    [false, true, 0],
  ])("with the day met %s and the grass grown %s, says so %i times", (isMet, grew, times) => {
    show({ met: isMet, days: { streak: 0, week: [], grass: 0, grew } });
    expect(screen.queryAllByText("오늘만큼 풀이 자랐어요")).toHaveLength(times);
  });

  const met = {
    met: true,
    days: {
      streak: 2,
      week: [{ date: Date.UTC(2027, 0, 5), state: "met" as const }],
      grass: 5,
      grew: true,
    },
    metFrom: 0.4,
  };
  const moving = () => ({
    day: document.querySelectorAll("[class*=met-]").length > 0,
    grass: document.querySelectorAll("[class*=grass-shade-grows]").length > 0,
  });

  it("moves a day just met and the grass, until the lines under them show", () => {
    show(met);
    expect(moving()).toEqual({ day: true, grass: true });
    // The name React knows it by in jsdom, which has no animations.
    fireEvent(
      document.querySelector(".met-line") as Element,
      new Event("webkitAnimationEnd", { bubbles: true }),
    );
    expect(moving()).toEqual({ day: false, grass: false });
  });

  it("leaves a full grass still, and all where the session did not meet the day", () => {
    const { unmount } = show({ ...met, days: { ...met.days, grew: false } });
    expect(moving()).toEqual({ day: true, grass: false });
    unmount();
    show({ ...met, metFrom: null });
    expect(moving()).toEqual({ day: false, grass: false });
  });

  it("does not move again where the page is left and come back to", async () => {
    const page = (mode: "visible" | "hidden") => <Activity mode={mode}>{view(met)}</Activity>;
    const { rerender } = render(page("visible"));
    await act(() => new Promise((drawn) => requestAnimationFrame(drawn)));
    expect(moving().day).toBe(true);
    rerender(page("hidden"));
    rerender(page("visible"));
    expect(moving()).toEqual({ day: false, grass: false });
  });
});
