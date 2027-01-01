import { act, render } from "@testing-library/react";
import { Activity } from "react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { testRouter } from "@/testing/router";

import { markAnswerSaved } from "../answer-saved";
import { StudyFreshness } from "../components/study-freshness";

/**
 * The page, read on the server at [readAt]. The App Router hides a page it leaves in an Activity,
 * and shows it again on a back.
 */
const page = (readAt: number, mode: "visible" | "hidden" = "visible") => (
  <Activity mode={mode}>
    <StudyFreshness readAt={readAt} />
  </Activity>
);

/** An answer the server stored at [at]. */
function saved(at: number) {
  act(() => {
    markAnswerSaved(at);
  });
}

// The store is this file's own and keeps the latest time, so each test's times are later than
// every earlier test's.
let read = 0;
beforeEach(() => {
  read += 10_000_000;
});

describe("StudyFreshness", () => {
  // First, while the file's store holds no saved answer.
  it("reads nothing again when no answer was saved, though the page hides and shows again", () => {
    const view = render(page(read));
    view.rerender(page(read, "hidden"));
    view.rerender(page(read));
    expect(testRouter.refresh).not.toHaveBeenCalled();
    // Control: the same page, shown, reads again once an answer stored after its read lands.
    saved(read + 1_000);
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("reads the page again when it first mounts after an answer stored after its data was read", () => {
    // The router evicted the page, and draws it again from its cache, read before the answer.
    saved(read + 1_000);
    render(page(read));
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("reads the page again once when it shows again after an answer landed while it was away", () => {
    const view = render(page(read));
    view.rerender(page(read, "hidden"));
    saved(read + 1_000);
    expect(testRouter.refresh).not.toHaveBeenCalled();

    view.rerender(page(read));
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    // Shown again with nothing saved since, it reads nothing again.
    view.rerender(page(read, "hidden"));
    view.rerender(page(read));
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    // Read again, at a later time, it asks for nothing more.
    view.rerender(page(read + 2_000));
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("reads the page again once when an answer still in flight lands while it is shown", () => {
    render(page(read));
    saved(read + 1_000);
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("reads nothing again for an answer stored before the page read its data", () => {
    saved(read - 1_000);
    const view = render(page(read));
    expect(testRouter.refresh).not.toHaveBeenCalled();
    // Control: one stored after the read, while the page is away, is read on its return.
    view.rerender(page(read, "hidden"));
    saved(read + 1_000);
    view.rerender(page(read));
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });
});

describe("StudyFreshness over the start of a study day", () => {
  const minute = 60_000;
  // 03:00 where the tests run, an hour before a study day starts.
  const night = new Date(2026, 9, 15, 3).getTime();

  let shown: DocumentVisibilityState = "visible";
  function setShown(state: DocumentVisibilityState) {
    shown = state;
    act(() => {
      document.dispatchEvent(new Event("visibilitychange"));
    });
  }
  function pass(ms: number) {
    act(() => {
      vi.advanceTimersByTime(ms);
    });
  }

  beforeEach(() => {
    vi.useFakeTimers({ now: night });
    shown = "visible";
    vi.spyOn(document, "visibilityState", "get").mockImplementation(() => shown);
  });
  afterEach(() => {
    vi.useRealTimers();
    vi.restoreAllMocks();
  });

  it("reads a page left open again once the day starts, and not before", () => {
    const view = render(page(night));
    pass(59 * minute);
    setShown("visible");
    expect(testRouter.refresh).not.toHaveBeenCalled();
    pass(minute);
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    // Read in the new day, it waits for the next.
    view.rerender(page(night + 60 * minute));
    pass(60 * minute);
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("reads a page hidden over the start again when it is seen, not while it is hidden", () => {
    render(page(night));
    setShown("hidden");
    pass(120 * minute);
    expect(testRouter.refresh).not.toHaveBeenCalled();
    setShown("visible");
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
  });

  it("asks a server whose clock is behind once a minute, not at once", () => {
    const view = render(page(night));
    pass(60 * minute);
    view.rerender(page(night + 60 * minute - 1_000));
    pass(minute / 2);
    expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    pass(minute / 2);
    expect(testRouter.refresh).toHaveBeenCalledTimes(2);
  });
});
