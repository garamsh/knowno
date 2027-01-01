import { act, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { StudyTimeAsk, studyTimeAskedKey } from "../components/study-time-ask";

const save = vi.fn(() => Promise.resolve({ saved: true as const }));

function ask(owner: string, way: "up" | "down") {
  const view = render(
    <StudyTimeAsk owner={owner} way={way} current={20} minutes={30} cards={138} save={save} />,
  );
  act(() => {
    vi.runAllTimers();
  });
  return view;
}

describe("the one-time question of the day's time", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    window.localStorage.clear();
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  it("asks an account once each way", () => {
    ask("one", "up").unmount();
    expect(window.localStorage.getItem(studyTimeAskedKey)).toBe('{"one":["up"]}');

    ask("one", "up").unmount();
    expect(screen.queryByRole("dialog")).toBeNull();
    ask("one", "down");
    expect(screen.getByRole("dialog", { name: "하루 30분으로 줄여 볼까요?" })).toBeInTheDocument();
  });

  it("asks another account on the same browser", () => {
    window.localStorage.setItem(studyTimeAskedKey, '{"one":["up"]}');
    ask("two", "up");
    expect(
      screen.getByRole("dialog", { name: "하루 30분으로 늘려 볼까요?" }),
    ).toHaveAccessibleDescription("하루 약 138장이에요");
  });

  it("waits while another dialog is open, and is not counted as asked", () => {
    const other = document.body.appendChild(document.createElement("dialog"));
    other.setAttribute("open", "");
    ask("one", "up");
    expect(screen.queryByRole("button", { name: "30분으로 바꾸기" })).toBeNull();
    expect(window.localStorage.getItem(studyTimeAskedKey)).toBeNull();
    other.remove();
  });

  it("takes the focus itself, as it opened by itself, and keeps Tab inside from there", () => {
    ask("one", "up");
    const dialog = screen.getByRole("dialog");
    expect(dialog).toHaveFocus();
    fireEvent.keyDown(dialog, { key: "Tab", shiftKey: true });
    expect(screen.getByRole("button", { name: "20분 그대로" })).toHaveFocus();
  });

  it("saves the time offered, or leaves the one kept", async () => {
    ask("one", "up");
    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "20분 그대로" }));
      await Promise.resolve();
    });
    expect(screen.queryByRole("dialog")).toBeNull();
    expect(save).not.toHaveBeenCalled();

    ask("two", "up");
    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "30분으로 바꾸기" }));
      await Promise.resolve();
    });
    expect(save).toHaveBeenCalledWith(30);
  });
});
