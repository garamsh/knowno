import { act, fireEvent, render, screen, within } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import type { DeckId } from "@/features/decks";
import { arriveAt } from "@/design/use-address";

import { ExamOnArrival, ExamRow } from "../components/exam-entry";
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

const [a, b, z] = ["a", "b", "z"] as [DeckId, DeckId, DeckId];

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

describe("the exam row", () => {
  it("offers 시험 모드 while off, and says how far off the exam is while on", () => {
    const { unmount } = render(<ExamRow setup={setupOf()} />);
    expect(screen.getByRole("button")).toHaveTextContent("시험 모드날짜에 맞춰 할 양을 정해요");
    unmount();

    render(<ExamRow setup={setupOf({ exam: { date: "2027-01-31", deckIds: [a, b, z] } })} />);
    // A note that is gone is not counted.
    expect(screen.getByRole("button")).toHaveTextContent("시험까지 30일1월 31일, 노트 2개");
  });

  it("says the exam is today on its day, and is off once none of its notes is left", () => {
    const { unmount } = render(
      <ExamRow setup={setupOf({ exam: { date: "2027-01-01", deckIds: [a] } })} />,
    );
    expect(screen.getByRole("button")).toHaveTextContent("오늘이 시험 날이에요");
    unmount();

    render(<ExamRow setup={setupOf({ exam: { date: "2027-01-31", deckIds: [z] } })} />);
    expect(screen.getByRole("button")).toHaveTextContent("날짜에 맞춰 할 양을 정해요");
  });

  it("shows an account without 플러스 what 플러스 opens, and no sheet", async () => {
    render(<ExamRow setup={setupOf({ plus: false })} />);
    await press(screen.getByRole("button"));

    const popup = screen.getByRole("dialog", { name: "시험에 맞춰 공부해 볼까요?" });
    expect(popup).toHaveAccessibleDescription("플러스를 구독하면 쓸 수 있어요");
    expect(within(popup).getByRole("link", { name: "플러스 알아보기" })).toHaveAttribute(
      "href",
      "/account/plan",
    );
    expect(screen.queryByRole("checkbox")).toBeNull();
  });
});

describe("the exam sheet", () => {
  it("turns on nothing until a note is chosen, then says what a day takes and saves", async () => {
    const setup = setupOf();
    render(<ExamRow setup={setup} />);
    await press(screen.getByRole("button"));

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
    render(<ExamRow setup={setup} />);
    await press(screen.getByRole("button"));
    await press(screen.getByRole("checkbox", { name: /고려/ }));

    expect(screen.getByText("하루 80장씩 하면")).toBeInTheDocument();
    expect(screen.getByText("656장 중 약 280장을 볼 수 있어요")).toBeInTheDocument();
    expect(screen.getByText("모두 보려면 하루 평균 약 170장")).toBeInTheDocument();
  });

  it("chooses the date from a calendar that offers neither today nor a day past", async () => {
    render(<ExamRow setup={setupOf()} />);
    await press(screen.getByRole("button"));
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
    render(<ExamRow setup={setup} />);
    await press(screen.getByRole("button"));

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
    render(<ExamRow setup={setup} />);
    await press(screen.getByRole("button"));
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
