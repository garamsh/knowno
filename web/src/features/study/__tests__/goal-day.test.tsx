import { act, render, screen } from "@testing-library/react";
import { StrictMode } from "react";
import { runInNewContext } from "node:vm";
import { renderToString } from "react-dom/server";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { GoalDay, goalDayKey, goalDayMs, GoalStreak } from "../components/goal-day";
import type { DayState } from "../study-days";

const today = Date.UTC(2026, 9, 15);
const end = today + 28 * 3_600_000;
const partly: DayState = { finished: 2, goal: 5 };

let reduced = false;

const view = (state: DayState, { owner = "a", date = today, until = end } = {}) => (
  <StrictMode>
    <GoalDay owner={owner} today={{ date, state }} end={until} grew>
      <GoalStreak streak={4} week={[{ date, state }]} />
    </GoalDay>
  </StrictMode>
);

const moving = () => document.querySelector(".met-check") !== null;
const from = () =>
  document.querySelector<SVGElement>(".met-fill")?.style.getPropertyValue("--met-from");
const held = () => document.querySelector("[data-goal-hold]") !== null;

/** Opens 홈 as [state] has it, lets a frame draw it, and says whether it moved. */
function open(state: DayState, options?: Parameters<typeof view>[1]) {
  const drawn = render(view(state, options));
  const moved = moving();
  act(() => {
    vi.advanceTimersByTime(20);
  });
  return { ...drawn, moved };
}

beforeEach(() => {
  vi.useFakeTimers({ now: today + 9 * 3_600_000 });
  reduced = false;
  vi.stubGlobal("matchMedia", () => ({
    matches: reduced,
    addEventListener: () => {},
    removeEventListener: () => {},
  }));
  localStorage.clear();
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("GoalDay", () => {
  it("fills today from where 홈 last showed it, and ends within 2 s", () => {
    open(partly).unmount();
    const { moved } = open("met");
    expect(moved).toBe(true);
    // 2 of 5 done: the fill starts three fifths of the circle down.
    expect(from()).toBe("15.36px");
    expect(goalDayMs).toBeLessThanOrEqual(2000);
    act(() => {
      vi.advanceTimersByTime(goalDayMs);
    });
    expect(moving()).toBe(false);
  });

  it("reads the count as it ends, while it moves", () => {
    open("met");
    expect(screen.getByRole("heading", { name: "4일 연속" })).toBeVisible();
  });

  it("moves once a day, not again on the next 홈 or after more study", () => {
    open("met").unmount();
    expect(open("met").moved).toBe(false);
  });

  it("does not move where today is not met", () => {
    expect(open(partly).moved).toBe(false);
  });

  it("is drawn as it ends under reduce motion, and counts as seen", () => {
    reduced = true;
    const first = open("met");
    expect(first.moved).toBe(false);
    first.unmount();
    reduced = false;
    expect(open("met").moved).toBe(false);
  });

  it("keeps each account's day apart", () => {
    open(partly).unmount();
    const other = open("met", { owner: "b" });
    expect(from()).toBe("25.60px");
    other.unmount();
    const own = open("met");
    expect(from()).toBe("15.36px");
    own.unmount();
    expect(open("met", { owner: "b" }).moved).toBe(false);
  });

  it("takes nothing from the day before, and drops a day gone by", () => {
    open(partly).unmount();
    const next = today + 24 * 3_600_000;
    const stale = open("met", { until: today });
    expect(stale.moved).toBe(false);
    stale.unmount();
    open("met", { date: next, until: next + 28 * 3_600_000 });
    expect(from()).toBe("25.60px");
    expect(Object.keys(JSON.parse(localStorage.getItem(goalDayKey) ?? "{}") as object)).toEqual([
      "a",
    ]);
  });

  it("waits while the tab is hidden", () => {
    const visibility = vi.spyOn(document, "visibilityState", "get").mockReturnValue("hidden");
    open("met");
    expect(moving()).toBe(false);
    visibility.mockReturnValue("visible");
    act(() => {
      document.dispatchEvent(new Event("visibilitychange"));
    });
    expect(moving()).toBe(true);
    visibility.mockRestore();
  });

  it("holds a served 홈's streak back until the movement starts, only while unseen", () => {
    const html = renderToString(view("met"));
    const script = /<script>(.*?)<\/script>/s.exec(html)?.[1] ?? "";
    const run = () => {
      const parentElement = document.createElement("div");
      // The script reads the element it stands in.
      runInNewContext(script, {
        localStorage,
        matchMedia: window.matchMedia.bind(window),
        document: { currentScript: { parentElement } },
      });
      return parentElement.hasAttribute("data-goal-hold");
    };
    expect(run()).toBe(true);
    reduced = true;
    expect(run()).toBe(false);
    reduced = false;
    open("met");
    expect(run()).toBe(false);
    expect(held()).toBe(false);
  });

  it("serves no script where today is not met", () => {
    expect(renderToString(view(partly))).not.toContain("<script>");
  });
});
