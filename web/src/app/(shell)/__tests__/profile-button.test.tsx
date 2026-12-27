import { cleanup, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it } from "vitest";

import { ProfileButton } from "../_components/profile-button";

/** The circle of the one profile button drawn. */
const circle = () => screen.getByRole("link", { name: "설정" }).firstElementChild;

describe("the profile button", () => {
  afterEach(cleanup);

  it.each(["K", null])(
    "in the side menu, as white as a raised button, is a flat circle on the current item's tint, with the initial %s",
    (initial) => {
      render(<ProfileButton initial={initial} labelled />);

      expect(circle()).toHaveClass("bg-brand-tint", "text-accent");
      expect(circle()?.className).not.toMatch(/shadow|bg-surface/);
      expect(circle()?.textContent).toBe(initial ?? "");
      expect(circle()?.querySelector("svg") === null).toBe(initial !== null);
    },
  );

  it("on the hero stays white over its edge", () => {
    render(<ProfileButton initial="K" onHero />);

    expect(circle()).toHaveClass("bg-hero-button", "text-on-hero-button");
    expect(circle()?.className).toContain("shadow-");
  });
});
