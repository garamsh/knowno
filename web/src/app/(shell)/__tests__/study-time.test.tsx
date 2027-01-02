import { cleanup, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import { type DayTime, loadEngine } from "@/features/study";
import type { DayProgress } from "@/features/study";
import { cardRow, deckRow, reviewRow, start, memoryRow, day } from "@/testing/library";
import { server } from "@/testing/mocks/server";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { Profile } from "../account/_components/profile";
import { Study } from "../account/study/study";
import { Today } from "../_components/today";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

// The picked time the day is counted from, which the tests that say so set: none is an account
// the feature is not open to.
const counted = vi.hoisted(() => ({
  time: null as DayTime | null,
  minutes: null as number | null,
  // The day an exam counts: no time, the picked minutes kept, and the exam to draw.
  exam: null as null | { date: string; deckIds: string[] },
  studyMinutes: null as number | null,
  goal: null as number | null,
}));
vi.mock("@/features/study/day-progress", async (importActual) => {
  const actual = await importActual<{ readDayProgress: (...args: unknown[]) => DayProgress }>();
  return {
    readDayProgress: (...args: unknown[]) => {
      const progress = actual.readDayProgress(...args);
      return {
        ...progress,
        time: counted.time,
        studyMinutes: counted.time?.chosen ?? counted.studyMinutes,
        minutes: counted.minutes ?? progress.minutes,
        goal: counted.goal ?? progress.goal,
      };
    },
  };
});
vi.mock("@/features/study/read-exam", () => ({
  readExamOpen: () => Promise.resolve(counted.time !== null || counted.studyMinutes !== null),
  readExam: () => Promise.resolve(counted.exam),
  readExamToday: () => Promise.resolve(null),
}));

const basis = {
  due: { today: 1, week: 1, overdue: 1 },
  unstarted: 100,
  pace: { reviewMs: 10_000, firstMs: 20_000 },
};
const picked = (over: Partial<DayTime> = {}): DayTime => ({
  chosen: 10,
  stretched: false,
  basis,
  ask: null,
  ...over,
});

beforeAll(async () => {
  await loadEngine();
}, 30_000);

describe("하루 학습 시간 on 홈 and in 설정", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    postgrest.seed("decks", deckRow("d-a", "Alpha"));
    postgrest.seed("cards", cardRow("a", "d-a", "a"), cardRow("b", "d-a", "b"));
  });
  afterEach(() => {
    counted.time = null;
    counted.minutes = null;
    counted.exam = null;
    counted.studyMinutes = null;
    counted.goal = null;
    window.localStorage.clear();
    vi.useRealTimers();
  });

  const line = () => document.getElementById("hero-time")?.textContent;
  const answerOne = () => {
    const at = start - 3_600_000;
    postgrest.seed(
      "card_memories",
      memoryRow("b", { stability: 30, difficulty: 5, lastReview: at, due: start + 9 * day }),
    );
    postgrest.seed("reviews", reviewRow("r", "b", at, 6_000));
  };

  it("shows nothing of it, on 홈, 학습 or 설정, to an account it is not open to", async () => {
    counted.minutes = 90;

    await render(Today, {});
    expect(screen.getByRole("heading", { name: "오늘의 목표 2장" })).toBeInTheDocument();
    expect(screen.getByText("오늘의 목표")).not.toHaveClass("sr-only");
    expect(screen.queryByRole("button", { name: /목표/ })).not.toBeInTheDocument();
    expect(line()).toBe("약 90분");
    cleanup();

    await render(Study, {});
    expect(screen.queryByText("하루 학습 시간")).not.toBeInTheDocument();
    cleanup();

    await render(Profile, {});
    expect(screen.queryByRole("link", { name: "학습" })).not.toBeInTheDocument();
  });

  it("opens the sheet from 홈's 오늘의 목표, with the time kept", async () => {
    counted.time = picked({ chosen: 30 });
    const user = userEvent.setup();

    await render(Today, {});
    await user.click(screen.getByRole("button", { name: "오늘의 목표" }));

    const sheet = within(screen.getByRole("dialog", { name: "하루 학습 시간" }));
    expect(sheet.getByRole("button", { name: "30분, 직접 쓰기" })).toBeInTheDocument();
    expect(sheet.getByRole("button", { name: "저장" })).toBeEnabled();
    expect(screen.getByRole("heading", { name: "오늘의 목표 2장" })).toBeInTheDocument();
  });

  const later = (id: string) =>
    memoryRow(id, { stability: 30, difficulty: 5, lastReview: start - day, due: start + 9 * day });
  const open = async (name: string) => {
    await userEvent.setup().click(screen.getByRole("button", { name }));
    expect(screen.getByRole("dialog", { name: "하루 학습 시간" })).toBeInTheDocument();
  };

  it("keeps the button over the goal once it is reached", async () => {
    counted.time = picked();
    for (const id of ["a", "b"]) {
      postgrest.seed("card_memories", later(id));
      postgrest.seed("reviews", reviewRow(`r-${id}`, id, start - 3_600_000, 6_000));
    }

    await render(Today, {});
    expect(screen.getByRole("heading", { name: "오늘의 목표 2장" })).toBeInTheDocument();
    expect(screen.getByText("2장 공부했어요")).toBeInTheDocument();
    await open("오늘의 목표");
  });

  it("offers the picked time on a day with no card to review", async () => {
    counted.time = picked({ chosen: 90 });
    postgrest.seed("card_memories", later("a"), later("b"));

    await render(Today, {});
    expect(screen.getByRole("heading", { name: /카드가 없어요/ })).toBeInTheDocument();
    await open("하루 1시간 30분");
  });

  it("offers 시험 모드 on such a day while an exam is on, whose sheet shows no time", async () => {
    counted.studyMinutes = 30;
    counted.exam = { date: "2026-02-14", deckIds: ["d-a"] };
    postgrest.seed("card_memories", later("a"), later("b"));

    await render(Today, {});
    await open("시험 모드");
  });

  it("names the count in the line under it on a day studied with no goal", async () => {
    counted.studyMinutes = 30;
    counted.exam = { date: "2026-02-14", deckIds: ["d-a"] };
    counted.goal = 0;
    answerOne();

    await render(Today, {});
    // The heading says it to a screen reader, and the line under the count shows it once.
    expect(screen.getByRole("heading", { name: "오늘 공부한 카드 1장" })).toBeInTheDocument();
    expect(screen.getByText("오늘 공부한 카드", { selector: "p" })).toHaveAttribute(
      "aria-hidden",
      "true",
    );
    await open("시험 모드");
  });

  it("has no button on such a day where the time is not open, nor with no card", async () => {
    postgrest.seed("card_memories", later("a"), later("b"));
    await render(Today, {});
    expect(screen.queryByRole("button", { name: /하루|목표|시험/ })).not.toBeInTheDocument();
    cleanup();

    counted.time = picked();
    postgrest.rows.cards = [];
    await render(Today, {});
    expect(screen.queryByRole("button", { name: /하루|목표|시험/ })).not.toBeInTheDocument();
  });

  it("keeps both ways into the sheet while an exam is on, with the days left", async () => {
    counted.studyMinutes = 30;
    counted.exam = { date: "2026-02-14", deckIds: ["d-a"] };
    const user = userEvent.setup();

    await render(Today, {});
    await user.click(screen.getByRole("button", { name: "오늘의 목표" }));
    const sheet = within(screen.getByRole("dialog", { name: "하루 학습 시간" }));
    expect(sheet.getByText("시험까지 30일")).toBeInTheDocument();
    expect(sheet.getByRole("button", { name: "시간으로 맞추기" })).toBeInTheDocument();
    expect(sheet.queryByRole("button", { name: "저장" })).not.toBeInTheDocument();
    cleanup();

    await render(Study, {});
    await user.click(screen.getByRole("button", { name: "하루 학습 시간 시험까지 30일" }));
    expect(screen.getByRole("dialog", { name: "하루 학습 시간" })).toBeInTheDocument();
  });

  it("shows nothing of it to an account it is not open to while an exam is on", async () => {
    counted.exam = { date: "2026-02-14", deckIds: ["d-a"] };

    await render(Today, {});
    expect(screen.queryByRole("button", { name: /목표/ })).not.toBeInTheDocument();
    cleanup();

    await render(Study, {});
    expect(screen.queryByText("하루 학습 시간")).not.toBeInTheDocument();
  });

  it("says a long day in hours, and that reviews made it longer only before it is begun", async () => {
    counted.time = picked({ stretched: true });
    counted.minutes = 90;

    await render(Today, {});
    expect(line()).toBe("복습할 카드가 많아요, 약 1시간 30분");
    cleanup();

    counted.time = picked();
    await render(Today, {});
    expect(line()).toBe("약 1시간 30분");
    cleanup();

    counted.time = picked({ stretched: true });
    answerOne();
    await render(Today, {});
    expect(line()).toBe("1장 공부했어요");
  });

  it("asks on 홈 for a longer day once", async () => {
    counted.time = picked({ chosen: 20, ask: { way: "up", minutes: 30 } });

    await render(Today, {});
    expect(
      await screen.findByRole("dialog", { name: "하루 30분으로 늘려 볼까요?" }),
    ).toBeInTheDocument();
    cleanup();

    await render(Today, {});
    await new Promise((resolve) => setTimeout(resolve, 10));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
  });

  it("puts the time in 학습, which 설정 then offers with no conversation kept", async () => {
    counted.time = picked({ chosen: 90 });
    const user = userEvent.setup();

    await render(Profile, {});
    expect(screen.getByRole("link", { name: "학습" })).toHaveAttribute("href", "/account/study");
    cleanup();

    await render(Study, {});
    await user.click(screen.getByRole("button", { name: "하루 학습 시간 1시간 30분" }));
    expect(screen.getByRole("dialog", { name: "하루 학습 시간" })).toBeInTheDocument();
  });

  it("offers no 학습 in 설정 to a user with no note, as the phone does", async () => {
    counted.time = picked({ chosen: 90 });
    postgrest.rows.decks = [];
    postgrest.rows.cards = [];

    await render(Profile, {});
    expect(screen.queryByRole("link", { name: "학습" })).not.toBeInTheDocument();
    cleanup();

    await render(Study, {});
    expect(screen.queryByText("하루 학습 시간")).not.toBeInTheDocument();
  });
});
