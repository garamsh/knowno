import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { StreakDays } from "../components/streak-days";

const day = 86_400_000;
const week = Array.from({ length: 7 }, (_, index) => ({
  date: Date.UTC(2027, 0, 5) + index * day,
  state: index < 5 ? ("missed" as const) : ("met" as const),
}));

describe("the streak's days", () => {
  it("draws a day just met filling from where it stood, over the count before it, and reads both as they end", () => {
    const { container } = render(<StreakDays streak={2} week={week} metFrom={0.4} />);

    const streak = screen.getByRole("region", { name: "2일 연속" });
    expect(within(streak).getByRole("img").getAttribute("aria-label")).toMatch(/오늘, 채움$/);
    // The count before the day stands in the new one's place until the check comes.
    expect(container.querySelector(".met-count-before")).toHaveTextContent("1");
    expect(container.querySelector(".met-count-before")).toHaveAttribute("aria-hidden");
    const fills = container.querySelectorAll<SVGElement>(".met-fill");
    expect(fills).toHaveLength(1);
    expect(fills[0]?.closest("svg")).toHaveAttribute("data-today");
    // 60% of the circle's 25.6 is left to fill.
    expect(fills[0]?.style.getPropertyValue("--met-from")).toBe("15.36px");
    expect(container.querySelectorAll("[data-day=met]")).toHaveLength(2);
  });

  it("stands still where no day was just met", () => {
    const { container } = render(<StreakDays streak={2} week={week} />);

    expect(screen.getByRole("region", { name: "2일 연속" })).toBeInTheDocument();
    expect(container.querySelectorAll("[data-day=met]")).toHaveLength(2);
    expect(container.querySelector("[class*=met-]")).toBeNull();
  });

  it("draws today with nothing to review as any other such day, and one not yet met in its own colours", () => {
    const todayAs = (state: "rest" | "missed") => {
      const days = week.map((entry, index) => (index === 6 ? { ...entry, state } : entry));
      const { container, unmount } = render(<StreakDays streak={2} week={days} />);
      const ring = container.querySelector("[data-today] circle[fill=none]")?.getAttribute("class");
      const name = screen.getByText("오늘").closest("[class*=text-section]")?.className;
      unmount();
      return { ring, name };
    };

    const rest = todayAs("rest");
    expect(rest.ring).toBe("stroke-day-ring");
    expect(rest.name).toContain("text-day-text");
    // Control: a day still to be met keeps today's colours.
    const missed = todayAs("missed");
    expect(missed.ring).toBe("stroke-today-ring");
    expect(missed.name).toContain("text-today-text");
  });
});
