import { render } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { AppIcon } from "../app-icon";
import { iconDrawings, type AppGlyph } from "../icon-drawings";

const names = Object.keys(iconDrawings) as AppGlyph[];

/** The colours the icon's shapes are drawn in, back to front. */
const coloursOf = (container: HTMLElement) =>
  [...container.querySelectorAll("path")].map((path) =>
    path.getAttribute("fill") === "none" ? path.getAttribute("stroke") : path.getAttribute("fill"),
  );

describe("AppIcon", () => {
  it("draws a picture icon in its own colours and a tool icon in the text's", () => {
    expect(coloursOf(render(<AppIcon name="card-known" />).container)).toEqual([
      "var(--icon-yellow)",
      "var(--icon-leaf)",
    ]);
    expect(coloursOf(render(<AppIcon name="plus" />).container)).toEqual(["currentColor"]);
  });

  it("draws every icon in the text's colour alone when asked", () => {
    for (const name of names) {
      const colours = coloursOf(render(<AppIcon name={name} oneColour />).container);
      expect(new Set(colours), name).toEqual(new Set(["currentColor"]));
    }
  });

  it("leaves the whites of 홈's eyes open in one colour", () => {
    const shapes = (oneColour: boolean) =>
      coloursOf(render(<AppIcon name="home" oneColour={oneColour} />).container).length;
    expect([shapes(false), shapes(true)]).toEqual([4, 3]);
  });

  it("carries no name of its own", () => {
    const { container } = render(<AppIcon name="notes" />);
    expect(container.querySelector("svg")?.getAttribute("aria-hidden")).toBe("true");
    expect(container.querySelector("title")).toBeNull();
  });

  it("turns only while reading, and only where motion is allowed", () => {
    const turns = (name: AppGlyph) =>
      render(<AppIcon name={name} />).container.querySelector("svg")?.classList;
    expect(turns("reading")).toContain("motion-safe:animate-spin");
    expect(turns("rotate")).not.toContain("motion-safe:animate-spin");
  });
});
