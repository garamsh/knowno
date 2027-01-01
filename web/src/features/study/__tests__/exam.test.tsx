import { act, fireEvent, render, screen } from "@testing-library/react";
import { useState } from "react";
import { describe, expect, it, vi } from "vitest";

import type { DeckId } from "@/features/decks";
import { arriveAt } from "@/design/use-address";

import { ExamOnArrival, ExamOpen } from "../components/exam-entry";
import type { ExamSetup } from "../components/exam-types";
import type { ExamPlan } from "../exam-goal";

const enough: ExamPlan = {
  daysLeft: 30,
  perDay: 44,
  minutes: 9,
  covers: 388,
  total: 388,
  perDayForAll: 44,
  shortOfTime: false,
};

const [a, b] = ["a", "b"] as [DeckId, DeckId];

function setupOf(over: Partial<ExamSetup> = {}) {
  return {
    plus: true,
    today: "2027-01-01",
    notes: [
      { id: a, name: "한국사 고대", cards: 96 },
      { id: b, name: "한국사 고려", cards: 112 },
    ],
    exam: null,
    preview: vi.fn(() => Promise.resolve({ plan: enough })),
    save: vi.fn(() => Promise.resolve({ saved: true as const })),
    end: vi.fn(() => Promise.resolve({ saved: true as const })),
    ...over,
  } satisfies ExamSetup;
}

const press = async (element: HTMLElement) => {
  await act(async () => {
    fireEvent.click(element);
    await Promise.resolve();
  });
};

/** The sheet as a press of its button opens it, until it closes. */
function Opened({ setup }: { setup: ExamSetup }) {
  const [open, setOpen] = useState(true);
  return (
    open && (
      <ExamOpen
        setup={setup}
        close={() => {
          setOpen(false);
        }}
      />
    )
  );
}

describe("the exam sheet", () => {
  it("turns on nothing until a note is chosen, then says what a day takes and saves", async () => {
    const setup = setupOf();
    render(<Opened setup={setup} />);

    const on = screen.getByRole("button", { name: "시험 모드 켜기" });
    expect(on).toBeDisabled();
    expect(setup.preview).not.toHaveBeenCalled();
    expect(screen.queryByRole("button", { name: "시험 모드 끄기" })).toBeNull();

    await press(screen.getByRole("checkbox", { name: /한국사 고대 ?96장/ }));
    expect(setup.preview).toHaveBeenLastCalledWith("2027-01-31", [a]);
    expect(screen.getByText("하루 평균 약 44장, 약 9분")).toBeInTheDocument();
    expect(screen.getByText("시험 날 기억나도록 나눴어요")).toBeInTheDocument();

    await press(on);
    expect(setup.save).toHaveBeenCalledWith("2027-01-31", [a]);
    expect(screen.queryByRole("dialog")).toBeNull();
  });

  it("says how far the days get where they are too few", async () => {
    const short = { ...enough, perDay: 80, total: 656, covers: 280, perDayForAll: 170 };
    const setup = setupOf({
      preview: vi.fn(() => Promise.resolve({ plan: { ...short, shortOfTime: true } })),
    });
    render(<Opened setup={setup} />);
    await press(screen.getByRole("checkbox", { name: /고려/ }));

    expect(screen.getByText("하루 80장씩 하면")).toBeInTheDocument();
    expect(screen.getByText("656장 중 약 280장을 볼 수 있어요")).toBeInTheDocument();
    expect(screen.getByText("모두 보려면 하루 평균 약 170장")).toBeInTheDocument();
  });

  it("chooses the date from a calendar that offers neither today nor a day past", async () => {
    render(<Opened setup={setupOf()} />);
    await press(screen.getByRole("button", { name: /1월 31일 일요일 ?30일 남음/ }));

    expect(screen.getByRole("button", { name: "1월 31일 일요일" })).toHaveFocus();
    expect(screen.getByRole("button", { name: "1월 1일 금요일" })).toBeDisabled();
    expect(screen.getByRole("button", { name: "1월 2일 토요일" })).toBeEnabled();
    expect(screen.getByRole("button", { name: "이전 달" })).toBeDisabled();

    await press(screen.getByRole("button", { name: "1월 8일 금요일" }));
    expect(screen.getByRole("button", { name: /1월 8일 금요일 ?7일 남음/ })).toHaveFocus();
  });

  it("opens an exam that is on with its settings, to save or turn off", async () => {
    const setup = setupOf({ exam: { date: "2027-01-08", deckIds: [b] } });
    render(<Opened setup={setup} />);

    expect(screen.getByRole("checkbox", { name: /고려/ })).toBeChecked();
    expect(screen.getByRole("checkbox", { name: /고대/ })).not.toBeChecked();
    expect(screen.getByRole("button", { name: "저장" })).toBeEnabled();
    await press(screen.getByRole("button", { name: "시험 모드 끄기" }));
    expect(setup.end).toHaveBeenCalled();
    expect(screen.queryByRole("dialog")).toBeNull();
  });

  it("stays open and says why where a save is refused", async () => {
    const setup = setupOf({
      exam: { date: "2027-01-08", deckIds: [b] },
      save: vi.fn(() =>
        Promise.resolve({ saved: false as const, failure: "unreachable" as const }),
      ),
    });
    render(<Opened setup={setup} />);
    await press(screen.getByRole("button", { name: "저장" }));

    expect(screen.getByRole("alert")).toHaveTextContent("서버에 연결할 수 없어요");
    expect(screen.getByRole("dialog")).toBeInTheDocument();
  });
});

describe("a note page's 시험 모드", () => {
  it("opens the exam that is on with the note added to it", async () => {
    const setup = setupOf({ exam: { date: "2027-01-08", deckIds: [b] } });
    render(<ExamOnArrival setup={setup} deckId={a} />);
    expect(screen.queryByRole("dialog")).toBeNull();

    await act(async () => {
      arriveAt("exam");
      await Promise.resolve();
    });

    expect(window.location.hash).toBe("");
    expect(screen.getByRole("checkbox", { name: /고대/ })).toBeChecked();
    expect(screen.getByRole("checkbox", { name: /고려/ })).toBeChecked();
  });
});
