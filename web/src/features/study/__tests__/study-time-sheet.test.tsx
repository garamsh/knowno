import { act, fireEvent, render, screen, within } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";

import type { DeckId } from "@/features/decks";
import { unreachableMessage } from "@/design/read-failure";

import type { ExamSetup } from "../components/exam-types";
import { StudyTimeSheet } from "../components/study-time-sheet";

const deck = "a" as DeckId;

function setupOf(over: Partial<ExamSetup> = {}) {
  return {
    plus: true,
    today: "2027-01-01",
    notes: [{ id: deck, name: "한국사", cards: 96 }],
    exam: null,
    preview: vi.fn(() =>
      Promise.resolve({
        plan: {
          daysLeft: 30,
          perDay: 44,
          minutes: 9,
          covers: 96,
          total: 96,
          perDayForAll: 44,
          shortOfTime: false,
        },
      }),
    ),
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

function open(over: Partial<Parameters<typeof StudyTimeSheet>[0]> = {}) {
  const props = {
    minutes: 10,
    started: false,
    preview: (minutes: number) =>
      minutes * 5 >= 700 ? { cards: 700, all: true } : { cards: minutes * 5, all: false },
    exam: setupOf(),
    save: vi.fn(() => Promise.resolve({ saved: true as const })),
    close: vi.fn(),
    ...over,
  };
  render(<StudyTimeSheet {...props} />);
  return props;
}

const button = (name: string | RegExp) => screen.getByRole("button", { name });
const figure = () => button(/직접 쓰기$/);

describe("the study time sheet", () => {
  afterEach(() => {
    vi.useRealTimers();
  });

  it("follows − and +, the arrow keys and the times often picked, and keeps only on 저장", async () => {
    const props = open();
    expect(figure()).toHaveAccessibleName("10분, 직접 쓰기");
    expect(button("줄이기")).toHaveAttribute("aria-disabled", "true");
    expect(screen.queryByText("바꾼 시간은 내일부터예요")).toBeNull();

    await press(button("늘리기"));
    expect(figure()).toHaveAccessibleName("15분, 직접 쓰기");
    expect(screen.getByText("약 75장")).toBeInTheDocument();
    fireEvent.keyDown(button("늘리기"), { key: "ArrowUp" });
    fireEvent.keyDown(button("늘리기"), { key: "ArrowRight" });
    fireEvent.keyDown(figure(), { key: "ArrowLeft" });
    expect(figure()).toHaveAccessibleName("20분, 직접 쓰기");

    await press(button("2시간"));
    expect(button("2시간")).toHaveAttribute("aria-pressed", "true");
    expect(screen.getByText("약 600장")).toBeInTheDocument();
    await press(button("늘리기"));
    expect(screen.getByText("오늘 볼 카드 700장 모두")).toBeInTheDocument();
    expect(props.save).not.toHaveBeenCalled();

    await press(button("저장"));
    expect(props.save).toHaveBeenCalledWith(150);
    expect(props.close).toHaveBeenCalled();
  });

  it("goes on while + is held, and adds no step on letting go", () => {
    vi.useFakeTimers();
    open();
    const more = button("늘리기");
    fireEvent.pointerDown(more);
    act(() => {
      vi.advanceTimersByTime(450 + 130 * 2);
    });
    fireEvent.pointerUp(more);
    fireEvent.click(more);
    act(() => {
      vi.advanceTimersByTime(1000);
    });
    expect(figure()).toHaveAccessibleName("25분, 직접 쓰기");
  });

  it("takes a typed time to the nearest one that can be kept, and drops it on Escape", async () => {
    const props = open();
    await press(figure());
    const minutes = screen.getByRole("textbox", { name: "분" });
    expect(minutes).toHaveFocus();
    fireEvent.change(minutes, { target: { value: "47" } });
    expect(screen.getByText("약 225장")).toBeInTheDocument();
    fireEvent.keyDown(minutes, { key: "Escape" });
    expect(figure()).toHaveAccessibleName("10분, 직접 쓰기");
    expect(figure()).toHaveFocus();
    expect(props.close).not.toHaveBeenCalled();

    await press(figure());
    fireEvent.change(screen.getByRole("textbox", { name: "시간" }), { target: { value: "99" } });
    fireEvent.keyDown(screen.getByRole("textbox", { name: "분" }), { key: "Enter" });
    expect(figure()).toHaveAccessibleName("24시간, 직접 쓰기");

    await press(figure());
    fireEvent.change(screen.getByRole("textbox", { name: "시간" }), { target: { value: "1" } });
    fireEvent.change(screen.getByRole("textbox", { name: "분" }), { target: { value: "28" } });
    await press(button("저장"));
    expect(props.save).toHaveBeenCalledWith(90);
  });

  it("says a new time counts from tomorrow once a card was answered", () => {
    open({ started: true });
    expect(screen.getByText("바꾼 시간은 내일부터예요")).toBeInTheDocument();
  });

  it("keeps the time and says why where it could not be saved, and saves it on another press", async () => {
    const save = vi
      .fn()
      .mockResolvedValueOnce({ saved: false, failure: "unreachable" })
      .mockRejectedValueOnce(new Error("offline"))
      .mockResolvedValue({ saved: true });
    const props = open({ save });
    await press(button("30분"));
    await press(button("저장"));
    expect(screen.getByRole("alert")).toHaveTextContent(unreachableMessage);
    expect(figure()).toHaveAccessibleName("30분, 직접 쓰기");
    await press(button("저장"));
    expect(screen.getByRole("alert")).toHaveTextContent("저장하지 못했어요");
    expect(props.close).not.toHaveBeenCalled();
    await press(button("저장"));
    expect(props.close).toHaveBeenCalled();
  });

  it("opens the note list's 시험 모드 screen, and what 플러스 opens without it", async () => {
    open();
    expect(button(/^시험 모드/)).toHaveTextContent("시험 모드날짜에 맞춰 할 양을 정해요");
    expect(screen.queryByText("플러스")).toBeNull();
    await press(button(/^시험 모드/));
    expect(screen.getByRole("dialog", { name: "시험 모드" })).toBeInTheDocument();
  });

  it("shows an account without 플러스 what 플러스 opens", async () => {
    open({ exam: setupOf({ plus: false }) });
    expect(button(/^시험 모드/)).toHaveTextContent("플러스");
    await press(button(/^시험 모드/));
    const popup = screen.getByRole("dialog", { name: "시험에 맞춰 공부해 볼까요?" });
    expect(popup).toHaveAccessibleDescription("플러스를 구독하면 쓸 수 있어요");
    expect(within(popup).getByRole("link", { name: "플러스 알아보기" })).toHaveAttribute(
      "href",
      "/account/plan",
    );
    expect(screen.queryByRole("checkbox")).toBeNull();
  });

  it("shows the times to pick once the exam it opened on is off", () => {
    const props = {
      minutes: 30,
      started: false,
      save: () => Promise.resolve({ saved: true as const }),
      close: () => undefined,
    };
    const { rerender } = render(
      <StudyTimeSheet
        {...props}
        preview={null}
        exam={setupOf({ exam: { date: "2027-01-31", deckIds: [deck] } })}
      />,
    );
    expect(screen.queryByRole("button", { name: "저장" })).toBeNull();

    rerender(
      <StudyTimeSheet {...props} preview={() => ({ cards: 150, all: false })} exam={setupOf()} />,
    );
    expect(figure()).toHaveAccessibleName("30분, 직접 쓰기");
    expect(screen.getByText("약 150장")).toBeInTheDocument();
  });

  it("says the exam's date and notes on the button that opens it to change or turn off", async () => {
    const exam = setupOf({ exam: { date: "2027-01-31", deckIds: [deck] } });
    open({ exam });
    expect(button(/^시험 모드/)).toHaveTextContent("31시험 모드1월 31일, 노트 1개");

    await press(button(/^시험 모드/));
    expect(screen.getByRole("checkbox", { name: /한국사/ })).toBeChecked();
    await press(button("시험 모드 끄기"));
    expect(exam.end).toHaveBeenCalled();
  });

  it("stands the exam in the time's place, and turns it off only once asked", async () => {
    const exam = setupOf({ exam: { date: "2027-01-31", deckIds: [deck] } });
    open({ exam });
    await act(async () => {
      await Promise.resolve();
    });
    expect(screen.getByText("시험까지 30일")).toBeInTheDocument();
    expect(screen.getByText("하루 평균 약 44장")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "저장" })).toBeNull();
    expect(screen.queryByRole("button", { name: /직접 쓰기$/ })).toBeNull();

    await press(button("시간으로 맞추기"));
    const question = screen.getByRole("dialog", { name: "시험 모드를 끌까요?" });
    expect(question).toHaveAccessibleDescription("하루 10분으로 바뀌어요");
    // The question stands in the sheet's place, and 취소 brings the sheet back.
    const sheet = screen.getByText("하루 학습 시간").closest("dialog");
    expect(sheet).toHaveClass("invisible");
    await press(button("취소"));
    expect(sheet).not.toHaveClass("invisible");
    expect(exam.end).not.toHaveBeenCalled();

    await press(button("시간으로 맞추기"));
    await press(button("끄기"));
    expect(exam.end).toHaveBeenCalled();
  });

  it.each([
    ["on the exam's day", "2027-01-01", false, "약 44장"],
    ["short of time", "2027-01-31", true, "하루 44장씩"],
  ])("says no average %s", async (_, date, shortOfTime, line) => {
    const plan = { daysLeft: 30, perDay: 44, minutes: 9, covers: 80, total: 96, perDayForAll: 60 };
    open({
      exam: setupOf({
        exam: { date, deckIds: [deck] },
        preview: vi.fn(() => Promise.resolve({ plan: { ...plan, shortOfTime } })),
      }),
    });
    await act(async () => {
      await Promise.resolve();
    });
    expect(screen.getByText(line)).toBeInTheDocument();
  });
});
