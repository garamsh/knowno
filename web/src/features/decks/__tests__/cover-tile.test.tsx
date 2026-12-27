import { render } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { CoverTile } from "../components/cover-tile";
import { coverColumn, coverLine } from "../cover";

/** The tile and its painted side. */
function tile(props: { painted: number; from?: number }) {
  const { container, rerender } = render(<CoverTile cover="teapot" size="size-14" {...props} />);
  const box = container.firstElementChild as HTMLElement;
  return { box, side: () => box.firstElementChild as HTMLElement, rerender };
}

describe("a note's cover", () => {
  it("draws its column of the one file with the line where its share is, hidden from screen readers", () => {
    const { box, side } = tile({ painted: 0.5 });
    expect(box).toHaveAttribute("aria-hidden", "true");
    expect(box).toHaveClass("cover", "size-14");
    expect(box.style.getPropertyValue("--cover-column")).toBe(coverColumn("teapot"));
    expect(box.style.getPropertyValue("--cover-line")).toBe(coverLine("teapot", 0.5));
    expect(side()).toHaveClass("cover-painted");
  });

  it("spreads from an earlier smaller share, and not from a larger one or without one", () => {
    const grown = tile({ painted: 0.5, from: 0.2 });
    expect(grown.side()).toHaveClass("cover-spread");
    expect(grown.box.style.getPropertyValue("--cover-from")).toBe(coverLine("teapot", 0.2));
    expect(tile({ painted: 0.2, from: 0.5 }).side()).not.toHaveClass("cover-spread");
    expect(tile({ painted: 0.5 }).side()).not.toHaveClass("cover-spread");
  });

  it("plays the spread again for a later earlier share, and not for the same one", () => {
    const { side, rerender } = tile({ painted: 0.5, from: 0.2 });
    const first = side();
    rerender(<CoverTile cover="teapot" size="size-14" painted={0.5} from={0.2} />);
    expect(side()).toBe(first);
    rerender(<CoverTile cover="teapot" size="size-14" painted={0.7} from={0.5} />);
    expect(side()).not.toBe(first);
  });
});
