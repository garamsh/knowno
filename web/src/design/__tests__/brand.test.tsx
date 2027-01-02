import { act, fireEvent, render } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { Mascot, type MascotExpression } from "@/design/brand";

/** The page's one IntersectionObserver stand-in: what it observes, and whether it was let go. */
const observers: {
  callback: IntersectionObserverCallback;
  observed: Element[];
  disconnected: boolean;
}[] = [];

class FakeIntersectionObserver {
  private readonly own: (typeof observers)[number];
  constructor(callback: IntersectionObserverCallback) {
    this.own = { callback, observed: [], disconnected: false };
    observers.push(this.own);
  }
  observe(element: Element) {
    this.own.observed.push(element);
  }
  disconnect() {
    this.own.disconnected = true;
  }
}

/** Reports the mascot [width] px wide, on screen or not, to the observer watching it now. */
function show(width: number, onScreen = true) {
  const live = observers.filter((o) => !o.disconnected);
  expect(live).toHaveLength(1);
  const [observer] = live;
  const target = observer?.observed.at(-1);
  if (!observer || !target) throw new Error("no observer watches the mascot");
  act(() => {
    observer.callback(
      [
        {
          target,
          isIntersecting: onScreen,
          boundingClientRect: { width } as DOMRectReadOnly,
        } as IntersectionObserverEntry,
      ],
      {} as IntersectionObserver,
    );
  });
}

/** The page's ResizeObserver stand-in: its callback, what it observes and whether it was let go. */
const resizers: { callback: ResizeObserverCallback; observed: Element[]; disconnected: boolean }[] =
  [];

class FakeResizeObserver {
  private readonly own: (typeof resizers)[number];
  constructor(callback: ResizeObserverCallback) {
    this.own = { callback, observed: [], disconnected: false };
    resizers.push(this.own);
  }
  observe(element: Element) {
    this.own.observed.push(element);
  }
  disconnect() {
    this.own.disconnected = true;
  }
}

/** Reports the mascot drawn [width] px wide now, as the browser does when its box changes size. */
function resize(width: number) {
  const live = resizers.filter((r) => !r.disconnected);
  expect(live).toHaveLength(1);
  const [observer] = live;
  if (!observer) throw new Error("no observer watches the mascot's size");
  act(() => {
    observer.callback(
      [
        {
          target: { getBoundingClientRect: () => ({ width }) },
        } as unknown as ResizeObserverEntry,
      ],
      {} as ResizeObserver,
    );
  });
}

/** The system's reduce motion setting, which a test turns on and off. */
const reduce = { on: false, changed: new Set<EventListenerOrEventListenerObject>() };

function setReduceMotion(on: boolean) {
  reduce.on = on;
  const event = new Event("change");
  act(() => {
    for (const changed of reduce.changed) {
      if (typeof changed === "function") changed(event);
      else changed.handleEvent(event);
    }
  });
}

const still = () => document.querySelector("img");
const moving = () => document.querySelector("svg.mascot");

function mascot(expression: MascotExpression) {
  return render(<Mascot expression={expression} className="size-24" />);
}

beforeEach(() => {
  vi.useFakeTimers();
  observers.length = 0;
  resizers.length = 0;
  reduce.on = false;
  reduce.changed.clear();
  vi.stubGlobal("IntersectionObserver", FakeIntersectionObserver);
  vi.stubGlobal("ResizeObserver", FakeResizeObserver);
  // The code under test reads `matches` and listens for changes; the deprecated addListener and
  // removeListener are left out of the stand-in.
  vi.stubGlobal(
    "matchMedia",
    (query: string): Omit<MediaQueryList, "addListener" | "removeListener"> => ({
      get matches() {
        return query === "(prefers-reduced-motion: reduce)" && reduce.on;
      },
      media: query,
      onchange: null,
      addEventListener: (_: string, changed: EventListenerOrEventListenerObject) => {
        reduce.changed.add(changed);
      },
      removeEventListener: (_: string, changed: EventListenerOrEventListenerObject) => {
        reduce.changed.delete(changed);
      },
      dispatchEvent: () => false,
    }),
  );
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe("Mascot", () => {
  it("is its still file until it is seen on screen", () => {
    mascot("thinking");
    expect(still()?.getAttribute("src")).toContain("knowno-thinking.svg");
    expect(still()?.getAttribute("alt")).toBe("");
    expect(moving()).toBeNull();
  });

  it("on screen at 200 px breathes inline, hidden from screen readers, and blinks", () => {
    vi.spyOn(Math, "random").mockReturnValue(0.5);
    mascot("thinking");
    show(200);

    const svg = moving();
    expect(svg?.getAttribute("data-motion")).toBe("full");
    expect(svg?.getAttribute("aria-hidden")).toBe("true");
    expect(svg?.querySelector(".breath .eye")).not.toBeNull();
    expect(still()).toBeNull();

    // A roll of 0.5 waits 5 s and blinks once, shut for 110 ms.
    act(() => {
      vi.advanceTimersByTime(4999);
    });
    expect(svg?.getAttribute("data-eyes")).toBeNull();
    act(() => {
      vi.advanceTimersByTime(1);
    });
    expect(svg?.getAttribute("data-eyes")).toBe("shut");
    act(() => {
      vi.advanceTimersByTime(110);
    });
    expect(svg?.getAttribute("data-eyes")).toBeNull();
  });

  it("at 128 px breathes the happy one as the thinking one, its eyes open, with no part of its own", () => {
    mascot("happy");
    show(128);

    const svg = moving();
    expect(svg?.getAttribute("data-motion")).toBe("full");
    expect(svg?.querySelectorAll(".breath .eye .pupil")).toHaveLength(2);
    expect([...(svg?.children ?? [])].map((part) => part.getAttribute("class"))).toEqual([
      "breath",
    ]);
  });

  it("holds a sad blink for 160 ms", () => {
    vi.spyOn(Math, "random").mockReturnValue(0.5);
    mascot("sad");
    show(96);
    act(() => {
      vi.advanceTimersByTime(5000 + 159);
    });
    expect(moving()?.getAttribute("data-eyes")).toBe("shut");
    act(() => {
      vi.advanceTimersByTime(1);
    });
    expect(moving()?.getAttribute("data-eyes")).toBeNull();
  });

  it("moves by its size: still at 40 px, a blink alone from 41 px, everything from 128 px, 홈's 140 included", () => {
    const sizes: [MascotExpression, number, string | null][] = [
      ["thinking", 40, null],
      ["thinking", 41, "blink"],
      ["sad", 127, "blink"],
      ["happy", 127, "blink"],
      ["sleepy", 127, null],
      ["thinking", 128, "full"],
      ["happy", 128, "full"],
      ["sleepy", 128, "full"],
      ["thinking", 140, "full"],
      ["sleepy", 140, "full"],
    ];
    for (const [expression, width, motion] of sizes) {
      observers.length = 0;
      const { unmount } = mascot(expression);
      show(width);
      expect(
        moving()?.getAttribute("data-motion") ?? null,
        `${expression} at ${String(width)}`,
      ).toBe(motion);
      unmount();
    }
  });

  it("takes the drawing of the size it is resized to while it stays on screen, across 40 and 128 px, both ways", () => {
    mascot("thinking");
    show(64);
    expect(moving()?.getAttribute("data-motion")).toBe("blink");

    // Across 128 up: the breath joins the blink, the drawing kept.
    resize(140);
    expect(moving()?.getAttribute("data-motion")).toBe("full");
    // Down past 128, then past 40: the blink alone, then the still image.
    resize(64);
    expect(moving()?.getAttribute("data-motion")).toBe("blink");
    resize(40);
    expect(moving()).toBeNull();
    expect(still()).not.toBeNull();
    // And back up, from the still image to the moving drawing.
    resize(140);
    expect(moving()?.getAttribute("data-motion")).toBe("full");
    expect(still()).toBeNull();
    // Control: a width that crosses nothing changes nothing.
    resize(150);
    expect(moving()?.getAttribute("data-motion")).toBe("full");
  });

  it("swaps the still image and the moving drawing in a box of the same classes, so nothing shifts", () => {
    const { container } = render(<Mascot expression="thinking" className="size-24" />);
    const classOf = () => (still() ?? moving())?.getAttribute("class") ?? "";
    show(140);
    expect(classOf()).toContain("size-24");
    const moved = classOf().replace("mascot ", "");
    resize(30);
    expect(still()?.getAttribute("class")).toBe(moved);
    expect(container.children).toHaveLength(1);
  });

  it("keeps the still image of an expression with nothing to move at a size it is resized to", () => {
    mascot("sleepy");
    show(100);
    expect(moving()).toBeNull();
    resize(140);
    expect(moving()?.getAttribute("data-motion")).toBe("full");
    resize(100);
    expect(moving()).toBeNull();
  });

  it("under reduce motion is its still file, and nothing moves or waits to", () => {
    setReduceMotion(true);
    mascot("thinking");
    // Asked for reduced motion, it watches nothing and waits for no blink.
    expect(observers).toHaveLength(0);
    expect(resizers).toHaveLength(0);
    act(() => {
      vi.advanceTimersByTime(8000);
    });
    expect(vi.getTimerCount()).toBe(0);
    expect(moving()).toBeNull();
    expect(still()).not.toBeNull();

    // Control: with reduce motion off, the same mascot on screen moves.
    setReduceMotion(false);
    show(200);
    expect(moving()?.getAttribute("data-motion")).toBe("full");

    // Turned on while it moves, it stops at once.
    setReduceMotion(true);
    expect(moving()).toBeNull();
    expect(vi.getTimerCount()).toBe(0);
  });

  it("stops off screen, and leaves no observer or timer once gone", () => {
    const { unmount } = mascot("thinking");
    show(200);
    expect(moving()).not.toBeNull();
    expect(vi.getTimerCount()).toBe(1);

    show(200, false);
    expect(moving()).toBeNull();
    expect(still()).not.toBeNull();
    expect(vi.getTimerCount()).toBe(0);

    show(200);
    expect(vi.getTimerCount()).toBe(1);
    unmount();
    expect(vi.getTimerCount()).toBe(0);
    expect(observers.every((o) => o.disconnected)).toBe(true);
    expect(resizers.every((o) => o.disconnected)).toBe(true);
  });
});

describe("a Mascot that plays", () => {
  /** Shows one 140 px across at the page's top left, inside a button that counts its clicks. */
  function open(expression: MascotExpression = "thinking", width = 140) {
    vi.useFakeTimers({ toFake: ["requestAnimationFrame", "cancelAnimationFrame", "performance"] });
    const clicked = vi.fn();
    const view = render(
      <button type="button" onClick={clicked}>
        <Mascot plays expression={expression} className="size-mascot-hero" />
      </button>,
    );
    show(width);
    const drawing = moving();
    if (drawing) {
      drawing.getBoundingClientRect = () =>
        ({ left: 0, top: 0, width: 140, height: 140 }) as DOMRect;
    }
    return { ...view, clicked, drawing };
  }
  const run = (ms: number) => {
    act(() => {
      vi.advanceTimersByTime(ms);
    });
  };
  const style = (name: string, element: Element | null = moving()) =>
    Number.parseFloat((element as SVGElement).style.getPropertyValue(name));

  it("looks at the pointer anywhere on the page, and back once it has stood a while, asking for no frame after", () => {
    open();
    expect(vi.getTimerCount()).toBe(0);
    fireEvent.pointerMove(document.body, { clientX: 400, clientY: 60 });
    run(400);
    const eye = document.querySelector(".mascot .eye");
    expect(style("--look-x", eye)).toBeGreaterThan(5);
    run(6000);
    expect(Math.abs(style("--look-x", eye))).toBeLessThan(0.1);
    expect(vi.getTimerCount()).toBe(0);
  });

  it("gives under a press, smiling, and hops once it lifts, and the click goes through", () => {
    const { drawing, clicked } = open();
    if (!drawing) throw new Error("the mascot moves");
    expect(drawing.getAttribute("data-mood")).toBe("still");
    fireEvent.pointerDown(drawing, { clientX: 70, clientY: 70 });
    run(300);
    expect(drawing.getAttribute("data-mood")).toBe("smiling");
    expect(style("--play-height")).toBeLessThan(0.9);
    fireEvent.pointerUp(document.body);
    fireEvent.click(drawing);
    run(100);
    expect(style("--play-rise")).toBeLessThan(-50);
    expect(clicked).toHaveBeenCalledOnce();
  });

  it("does not hop where a scroll takes the press away, nor give under a press beside it", () => {
    const { drawing } = open();
    if (!drawing) throw new Error("the mascot moves");
    fireEvent.pointerDown(drawing, { clientX: 70, clientY: 70 });
    fireEvent.pointerCancel(document.body);
    run(100);
    expect(style("--play-rise")).toBe(0);
    run(4000);
    fireEvent.pointerDown(document.body, { clientX: 400, clientY: 70 });
    run(300);
    expect(drawing.getAttribute("data-mood")).toBe("still");
    expect(style("--play-height")).toBeCloseTo(1, 2);
  });

  it("stands under an open dialog", () => {
    open();
    const dialog = document.body.appendChild(document.createElement("dialog"));
    dialog.setAttribute("open", "");
    fireEvent.pointerMove(document.body, { clientX: 400, clientY: 60 });
    expect(vi.getTimerCount()).toBe(0);
    dialog.remove();
  });

  it.each(
    (["thinking", "happy", "sleepy"] as const).flatMap((expression) =>
      [140, 68].map((width) => [expression, width] as const),
    ),
  )("the %s one %i px across gives under a press and answers the lift", (expression, width) => {
    const { drawing, clicked } = open(expression, width);
    if (!drawing) throw new Error("the mascot moves");
    expect(drawing.getAttribute("data-mood")).toBe("still");
    // The drawing is 140 across whatever the width, so its middle is at 70.
    fireEvent.pointerDown(drawing, { clientX: 70, clientY: 70 });
    run(200);
    expect(drawing.getAttribute("data-mood")).toBe("smiling");
    expect(style("--play-height")).toBeLessThan(0.9);
    fireEvent.pointerUp(document.body);
    fireEvent.click(drawing);
    run(100);
    expect(style("--play-rise")).toBeLessThan(-50);
    expect(clicked).toHaveBeenCalledOnce();
    run(6000);
    expect(drawing.getAttribute("data-mood")).toBe("still");
    expect(vi.getTimerCount()).toBeLessThanOrEqual(1);
  });

  it("asks for no frame under a pointer that does not press a small one", () => {
    open("sleepy", 68);
    fireEvent.pointerMove(document.body, { clientX: 400, clientY: 60 });
    fireEvent.pointerDown(document.body, { clientX: 400, clientY: 60 });
    expect(vi.getTimerCount()).toBe(0);
  });

  it("stands as drawn once the expression it is played with changes", () => {
    const { drawing, rerender } = open("thinking");
    if (!drawing) throw new Error("the mascot moves");
    fireEvent.pointerDown(drawing, { clientX: 70, clientY: 70 });
    run(200);
    rerender(
      <button type="button">
        <Mascot plays expression="happy" className="size-mascot-hero" />
      </button>,
    );
    expect(moving()?.getAttribute("data-mood")).toBe("still");
    expect((moving() as SVGElement).style.getPropertyValue("--play-height")).toBe("");
  });

  it("is not played with where it is the sad one or 40 px or less, and lets go when it goes", () => {
    const sad = open("sad");
    expect(moving()?.hasAttribute("data-mood")).toBe(false);
    fireEvent.pointerMove(document.body, { clientX: 400, clientY: 60 });
    expect(vi.getTimerCount()).toBe(0);
    sad.unmount();

    observers.length = 0;
    const tiny = open("thinking", 40);
    expect(moving()).toBeNull();
    tiny.unmount();

    observers.length = 0;
    const played = open();
    fireEvent.pointerMove(document.body, { clientX: 400, clientY: 60 });
    expect(vi.getTimerCount()).toBe(1);
    played.unmount();
    expect(vi.getTimerCount()).toBe(0);
  });

  it("does not move under reduce motion", () => {
    reduce.on = true;
    const { container } = render(<Mascot plays expression="happy" className="size-mascot-hero" />);
    expect(container.querySelector("svg.mascot")).toBeNull();
    expect(observers).toHaveLength(0);
  });
});
