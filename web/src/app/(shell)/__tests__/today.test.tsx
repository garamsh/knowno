import { cleanup, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { loadEngine, studyDateOf, studyDayStart } from "@/features/study";

import { FakePostgrest } from "@/testing/mocks/postgrest";
import { otherUser, supabaseUnreachable, testUser } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { cardRow, day, deckRow, reviewRow, start, memoryRow, uuidOf } from "@/testing/library";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { chipTone } from "@/testing/chip";
import { signedInCookies } from "@/testing/session";
import { typeSizesOf } from "@/testing/type-sizes";

import { Study } from "../../study/_components/study";
import { Notes } from "../decks/_components/notes";
import { Today } from "../_components/today";

/** 홈 and the 노트 page, one above the other, as the two pages read the same library. */
const renderBoth = () =>
  render(
    async () => (
      <>
        {await Today()}
        {await Notes()}
      </>
    ),
    {},
  );

/** The 노트 page alone. */
const renderNotes = () => render(Notes, {});

// The study screen starts its session once the browser's engine has loaded; its first load
// compiles the module.
beforeAll(async () => {
  await loadEngine();
}, 30_000);

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

// 홈's ways into the chat, which the web does not offer, are drawn in the tests that say so.
const chat = vi.hoisted(() => ({ offered: false }));
vi.mock("@/features/assistant/offered", () => ({
  get chatOffered() {
    return chat.offered;
  },
}));

// The exam 홈 counts down to, which the tests that say so set; there is none in the others.
const exam = vi.hoisted(() => ({ date: null as string | null }));
vi.mock("@/features/study/read-exam", () => ({
  readExamOpen: () => Promise.resolve(exam.date !== null),
  readExam: () => Promise.resolve(exam.date === null ? null : { date: exam.date, deckIds: [] }),
  readExamToday: () => Promise.resolve(null),
}));

const due = { stability: 3, difficulty: 5, lastReview: start - 4 * day, due: start - day };
const notDue = { stability: 30, difficulty: 5, lastReview: start - day, due: start + 9 * day };

describe("홈 and the 노트 page", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
  });
  afterEach(() => {
    chat.offered = false;
    exam.date = null;
    vi.useRealTimers();
  });

  /** The row of the deck named [name]: a link named for the deck, its count and its chip. */
  const deckList = () => within(screen.getByRole("region", { name: "노트 목록" }));
  const row = (name: string) => deckList().getByRole("link", { name: new RegExp(`^${name}, `) });
  /** The hero's heading and the line under it, as drawn: "오늘의 목표 n장 · 약 m분". */
  const todayLine = () =>
    `${document.getElementById("hero-title")?.textContent ?? ""} · ${
      document.getElementById("hero-time")?.textContent ?? ""
    }`;
  /** Today's goal, as the hero states it before it is reached. */
  const goalCards = () => Number(/^오늘의 목표 (\d+)장/.exec(todayLine())?.[1]);
  /** The deck rows' names. */
  const rowNames = () =>
    deckList()
      .getAllByRole("link")
      .map((link) => link.getAttribute("aria-label"));

  it("shows the server's decks by name, with their progress and the cards to review", async () => {
    postgrest.seed("decks", deckRow("d-es", "Spanish"), deckRow("d-fr", "French"));
    postgrest.seed(
      "cards",
      cardRow("fr-new", "d-fr", "chat"),
      cardRow("fr-due", "d-fr", "chien"),
      cardRow("fr-later", "d-fr", "oiseau"),
      cardRow("es-later", "d-es", "gato"),
    );
    postgrest.seed("card_memories", memoryRow("fr-due", due), memoryRow("fr-later", notDue));
    postgrest.seed("card_memories", memoryRow("es-later", notDue));

    await renderBoth();

    // The sky, on the hero's colour under the app's name, holds the day alone; 공부하기, the one
    // primary, is on the ground under it.
    const hero = screen.getByRole("region", { name: "오늘의 목표 2장" });
    expect(hero).toHaveClass("bg-hero", "text-on-hero");
    expect(within(hero).getByRole("heading", { level: 1, name: "알아몰라" })).toBeInTheDocument();
    const study = screen.getByRole("link", { name: "공부하기" });
    expect(study).toHaveClass("bg-primary", "text-on-primary");
    expect(hero).not.toContainElement(study);
    expect(hero.compareDocumentPosition(study) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(todayLine()).toBe("오늘의 목표 2장 · 약 1분");
    expect(study).toHaveAttribute("href", `/study?decks=${uuidOf("d-fr")},${uuidOf("d-es")}`);
    expect(screen.getByRole("heading", { level: 1, name: "노트" })).toBeInTheDocument();
    expect(rowNames()).toEqual([
      "French, 볼 카드 1, 3장 중 2장 외우는 중",
      "Spanish, 1장 중 1장 외우는 중",
    ]);
    expect(row("French")).toHaveAttribute("href", `/decks/${uuidOf("d-fr")}`);
  });

  it("reads the study day in the time zone the browser's cookie names", async () => {
    postgrest.seed("decks", deckRow("d-a", "Alpha"));
    postgrest.seed("cards", cardRow("a", "d-a", "alpha"), cardRow("b", "d-a", "beta"));
    // 15:00 UTC the day before: 00:00 in Seoul, the day before that study day; 07:00 in Los
    // Angeles, inside the study day there.
    const answeredAt = start - 18 * 3_600_000;
    postgrest.seed("card_memories", memoryRow("b", { ...notDue, lastReview: answeredAt }));
    postgrest.seed("reviews", reviewRow("r1", "b", answeredAt, 20_000));

    // Without the cookie the day is read in Seoul.
    await render(Today, {});
    expect(screen.queryByText("1장 공부했어요")).not.toBeInTheDocument();
    cleanup();

    setRequestCookies([
      ...(await signedInCookies()),
      { name: "smartman-tz", value: "America/Los_Angeles" },
    ]);
    await render(Today, {});
    expect(todayLine()).toBe("오늘의 목표 2장 · 1장 공부했어요");
  });

  it("at the goal states the cards studied over it, under the happy mascot", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("a", "d-fr", "a"));
    postgrest.seed("card_memories", memoryRow("a", notDue));
    postgrest.seed("reviews", reviewRow("r-a", "a", start - 3_600_000, 6_000));

    await render(Today, {});

    const hero = screen.getByRole("region", { name: "오늘 공부한 카드 1장" });
    expect(within(hero).getByText("목표 1장")).toBeInTheDocument();
    expect(hero.querySelector('img[src*="knowno-happy"]')).not.toBeNull();
    expect(screen.getByRole("link", { name: "공부하기" })).toHaveClass("bg-primary");
  });

  it("counts the days to a saved exam under the day's line, and says the day itself", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("a", "d-fr", "a"));
    const today = studyDateOf(studyDayStart(start, "Asia/Seoul"), "Asia/Seoul");

    await render(Today, {});
    expect(screen.queryByText(/시험/)).not.toBeInTheDocument();
    cleanup();

    exam.date = new Date(Date.parse(today) + 30 * day).toISOString().slice(0, 10);
    await render(Today, {});
    expect(screen.getByText("시험까지 30일")).toBeInTheDocument();
    cleanup();

    exam.date = today;
    await render(Today, {});
    expect(screen.getByText("오늘이 시험 날이에요")).toBeInTheDocument();
  });

  it("with no review due says today rests, under the sleepy mascot, and marks today's circle", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("fr", "d-fr", "oiseau"));
    postgrest.seed("card_memories", memoryRow("fr", notDue));
    postgrest.seed("reviews", reviewRow("r-yesterday", "fr", start - day, 1_000));

    await render(Today, {});

    const hero = screen.getByRole("region", { name: "오늘은 복습할 카드가 없어요" });
    expect(within(hero).getByText("쉬어도 연속은 이어져요")).toBeInTheDocument();
    expect(hero.querySelector('img[src*="knowno-sleepy"]')).not.toBeNull();
    const week = screen.getByRole("region", { name: "1일 연속" });
    expect(within(week).getByRole("img")).toHaveAccessibleName(/오늘, 볼 카드 없음$/);
    expect(week.querySelectorAll("[data-day]")[6]).toHaveAttribute("data-day", "rest");
    const study = screen.getByRole("link", { name: "공부하기" });
    expect(study).toHaveClass("bg-primary");
    expect(study).toHaveAttribute("aria-keyshortcuts", "Enter");
  });

  it("leaves out tombstoned decks and cards, and the cards of a tombstoned deck", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"), deckRow("d-old", "Old", true));
    postgrest.seed(
      "cards",
      cardRow("fr-live", "d-fr", "chat"),
      cardRow("fr-gone", "d-fr", "chien", day, true),
      cardRow("old-live", "d-old", "maison"),
    );

    await renderBoth();

    expect(screen.queryByText("Old")).not.toBeInTheDocument();
    expect(rowNames()).toEqual(["French, 1장 중 0장 익힘"]);
    expect(goalCards()).toBe(1);
    // Control: the live deck and its live card are read and shown.
    expect(screen.getByRole("heading", { level: 1, name: "노트" })).toBeInTheDocument();
  });

  it("leaves out another user's public deck, which row-level security lets it read", async () => {
    const other = otherUser.id;
    postgrest.seed("decks", deckRow("d-fr", "French"), {
      ...deckRow("d-pub", "Public"),
      user_id: other,
      visibility: "public",
    });
    postgrest.seed("cards", cardRow("fr", "d-fr", "chat"), {
      ...cardRow("pub", "d-pub", "maison"),
      user_id: other,
    });

    await renderBoth();

    // Control: the user's own deck is read and counted.
    expect(rowNames()).toEqual(["French, 1장 중 0장 익힘"]);
    expect(goalCards()).toBe(1);
  });

  it("estimates the minutes from the user's paces of a review and a new card", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed(
      "cards",
      ...["un", "deux", "trois"].map((front) => cardRow(`due-${front}`, "d-fr", front)),
      ...["quatre", "cinq", "six", "sept"].map((front) => cardRow(`new-${front}`, "d-fr", front)),
    );
    postgrest.seed(
      "card_memories",
      ...["un", "deux", "trois"].map((front) => memoryRow(`due-${front}`, due)),
    );
    // A first day, with no answer stored: 3 at 11.2 s and 4 at 15.5 s.
    await renderBoth();
    expect(todayLine()).toBe("오늘의 목표 7장 · 약 2분");
  });

  it("says a card is unreadable when an earlier answer to a card answered today names it by no string", async () => {
    const unreadable =
      "이 앱이 읽을 수 없는 카드가 있어 불러오지 못했어요. 휴대폰 앱에서 카드를 확인해 주세요.";
    postgrest.seed("decks", deckRow("d-fr", "French"));
    // One card answered today, and one new, which is left.
    postgrest.seed("cards", cardRow("fr", "d-fr", "chat"), cardRow("new", "d-fr", "chien"));
    postgrest.seed("reviews", reviewRow("today", "fr", start - 3_600_000, 6_000));
    // Control: an earlier answer naming the card by its id is read.
    postgrest.seed("reviews", reviewRow("before", "fr", start - 2 * day, 6_000));
    await render(Today, {});
    expect(todayLine()).toBe("오늘의 목표 2장 · 1장 공부했어요");
    expect(screen.queryByText(unreadable)).not.toBeInTheDocument();
    cleanup();

    // The same answer with its card id held as a list, which the card filter still matches.
    postgrest.rows.reviews = postgrest.rows.reviews.map((row) =>
      row.id === "before" ? { ...row, card_id: [uuidOf("fr")] } : row,
    );
    await render(Today, {});

    const reason = screen.getByText(unreadable);
    // On the ground under the sky, in the streak's place over 시작, so it is on the one screen.
    const hero = screen.getByRole("region", { name: "오늘 할 카드" });
    expect(hero.compareDocumentPosition(reason) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(
      reason.compareDocumentPosition(screen.getByRole("link", { name: "공부하기" })) &
        Node.DOCUMENT_POSITION_FOLLOWING,
    ).toBeTruthy();
  });

  it("marks a deck its owner published with 공개, and no other", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French", false, "public"), deckRow("d-es", "Spanish"));
    postgrest.seed("cards", cardRow("fr", "d-fr", "chat"), cardRow("es", "d-es", "gato"));

    await renderBoth();

    expect(rowNames()).toEqual(["French, 공개, 1장 중 0장 익힘", "Spanish, 1장 중 0장 익힘"]);
    // 공개 in the one chip's neutral tone (ADR 0119).
    expect(chipTone(within(row("French")).getByText("공개"))).toBe("surface");
    // Control: the private deck's row carries no chip.
    expect(within(row("Spanish")).queryByText("공개")).not.toBeInTheDocument();
  });

  it("shows each request only its own user's decks, cards, states and pace", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"), {
      ...deckRow("d-other", "Other"),
      user_id: otherUser.id,
    });
    const fronts = ["un", "deux", "trois", "quatre", "cinq"];
    postgrest.seed(
      "cards",
      ...fronts.map((front) => cardRow(`fr-${front}`, "d-fr", front)),
      ...fronts.map((front) => ({
        ...cardRow(`other-${front}`, "d-other", front),
        user_id: otherUser.id,
      })),
    );
    // The other user's 40 answers of 25 s yesterday: one first answer and 39 reviews.
    postgrest.seed(
      "reviews",
      // Twenty cards first answered two days ago and reviewed yesterday.
      ...Array.from({ length: 40 }, (_, index) => ({
        ...reviewRow(
          `r-other-${String(index)}`,
          `h-other-${String(index % 20)}`,
          start - (index < 20 ? 2 : 1) * day,
          25_000,
        ),
        user_id: otherUser.id,
      })),
    );
    postgrest.seed(
      "card_memories",
      ...fronts.map((front) => memoryRow(`fr-${front}`, due)),
      ...fronts.map((front) => ({
        ...memoryRow(`other-${front}`, due, front === "un" ? 40 : 1),
        user_id: otherUser.id,
      })),
    );

    // Five reviews at the default pace, 11.2 s each.
    await renderBoth();
    expect(rowNames()).toEqual(["French, 볼 카드 5, 5장 중 5장 외우는 중"]);
    expect(todayLine()).toBe("오늘의 목표 5장 · 약 1분");
    cleanup();

    // The other user's next request reads theirs, and nothing of the first user's: 5 at 18.5 s.
    setRequestCookies(await signedInCookies(otherUser));
    await renderBoth();
    expect(rowNames()).toEqual(["Other, 볼 카드 5, 5장 중 5장 외우는 중"]);
    expect(todayLine()).toBe("오늘의 목표 5장 · 약 2분");
  });

  it("carries no account content: neither the email nor 로그아웃", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));

    await renderBoth();

    // Control: the deck list itself rendered.
    expect(screen.getByRole("heading", { level: 1, name: "노트" })).toBeInTheDocument();
    expect(screen.queryByText(testUser.email, { exact: false })).not.toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "로그아웃" })).not.toBeInTheDocument();
  });

  it("reads every page of a library larger than one PostgREST answer", async () => {
    postgrest.seed("decks", deckRow("d-big", "Big"));
    postgrest.seed(
      "cards",
      ...Array.from({ length: 1001 }, (_, index) =>
        cardRow(`c-${String(index)}`, "d-big", `w${String(index)}`),
      ),
    );

    await renderNotes();

    expect(rowNames()).toEqual(["Big, 1001장 중 0장 익힘"]);
    expect(postgrest.requests.filter((request) => request === "GET cards")).toHaveLength(2);
  });

  it("reads a library of exactly two pages with one request per page, the first counting them", async () => {
    postgrest.seed("decks", deckRow("d-big", "Big"));
    postgrest.seed(
      "cards",
      ...Array.from({ length: 2000 }, (_, index) =>
        cardRow(`c-${String(index)}`, "d-big", `w${String(index)}`),
      ),
    );

    await renderNotes();

    // Control: every card is read.
    expect(rowNames()).toEqual(["Big, 2000장 중 0장 익힘"]);
    expect(postgrest.requests.filter((request) => request === "GET cards")).toHaveLength(2);
  });

  it("filters the notes by name from the 노트 검색 field over them, and says so in the app's words when nothing matches", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"), deckRow("d-es", "Spanish"));
    await renderNotes();
    const user = userEvent.setup();

    const search = screen.getByRole("searchbox", { name: "노트 검색" });
    expect(rowNames()).toEqual(["French, 0장", "Spanish, 0장"]);
    await user.type(search, "fre");
    expect(rowNames()).toEqual(["French, 0장"]);

    await user.clear(search);
    await user.type(search, "zèbre");
    expect(screen.getByRole("status")).toHaveTextContent(
      "‘zèbre’ 노트가 없어요다른 낱말로 찾아 보세요",
    );
    expect(document.querySelector('main img[src*="knowno-"]')).toBeNull();
    await user.click(screen.getByRole("button", { name: "검색 지우기" }));
    expect(search).toHaveValue("");
    expect(search).toHaveFocus();
    expect(rowNames()).toEqual(["French, 0장", "Spanish, 0장"]);
    expect(screen.queryByRole("button", { name: "검색 지우기" })).not.toBeInTheDocument();
    cleanup();

    // Control: with no note, there is nothing to search.
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    await renderNotes();
    expect(screen.queryByRole("searchbox", { name: "노트 검색" })).not.toBeInTheDocument();
    expect(screen.queryByRole("status")).not.toBeInTheDocument();
  });

  it("heads the 노트 page with ⋯ 노트 메뉴 on a raised surface beside its title, which holds no primary fill", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    await renderNotes();

    const header = screen.getByRole("heading", { level: 1, name: "노트" }).closest("header");
    const menu = screen.getByRole("button", { name: "노트 메뉴" });
    expect(menu.closest("header")).toBe(header);
    expect(menu).toHaveClass("rounded-field", "bg-surface", "size-header-button");
    expect(menu.querySelector("svg")).not.toBeNull();
    // 새 노트 is a button beside it, its icon alone on the same surface.
    const add = screen.getByRole("button", { name: "새 노트" });
    expect(add.closest("header")).toBe(header);
    expect(add).toHaveClass("bg-surface", "size-header-button");
    expect(add).toHaveTextContent("");
    expect(document.querySelector(".bg-primary")).toBeNull();
    // Control: the selector finds a primary fill where the page draws one, 홈's first run.
    cleanup();
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    await render(Today, {});
    expect(document.querySelector(".bg-primary")).not.toBeNull();
  });

  it("reads no card's sides, which the deck list does not show", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("fr", "d-fr", "chat"));

    await renderNotes();

    // Control: the card is read and counted.
    expect(rowNames()).toEqual(["French, 1장 중 0장 익힘"]);
    expect(postgrest.selected.filter((read) => read.startsWith("cards: "))).toEqual([
      "cards: id,deck_id,created_at",
    ]);
  });

  it("says the server cannot be reached when PostgREST does not answer, under the page's heading", async () => {
    postgrest.fail("decks", 500);

    await render(Today, {});

    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("서버에 연결할 수 없어요. 연결을 확인하고 다시 시도해 주세요.");
    const heading = screen.getByRole("heading", { level: 1, name: "알아몰라" });
    expect(heading.compareDocumentPosition(alert) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    cleanup();

    // With nothing read, the heading stands alone above the failure.
    server.use(supabaseUnreachable);
    await render(Today, {});
    expect(screen.getByRole("heading", { level: 1, name: "알아몰라" })).toBeInTheDocument();
    expect(screen.getByRole("alert")).toHaveTextContent("서버에 연결할 수 없어요.");
  });

  it("puts a day that cannot be counted under the hero, in the week card's place, and over the notes on the 노트 page, and keeps 공부하기 on the hero", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("fr", "d-fr", "chat"));
    // Control: with the day read, neither page holds a notice, and 홈 holds the week card.
    await renderBoth();
    expect(screen.queryByRole("alert")).not.toBeInTheDocument();
    expect(screen.getByRole("region", { name: "0일 연속" })).toBeInTheDocument();
    cleanup();

    postgrest.fail("reviews", 500);
    await render(Today, {});
    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("서버에 연결할 수 없어요.");
    // The notice is white, where a white button does not show.
    expect(within(alert).getByRole("button", { name: "다시 시도" })).toHaveClass("bg-brand-tint");
    const hero = screen.getByRole("region", { name: "오늘 할 카드" });
    expect(hero.compareDocumentPosition(alert) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(screen.queryByRole("region", { name: /일 연속$/ })).not.toBeInTheDocument();
    expect(screen.getByRole("link", { name: "공부하기" })).toHaveAttribute(
      "href",
      `/study?decks=${uuidOf("d-fr")}`,
    );
    cleanup();

    await renderNotes();
    const notice = within(screen.getByRole("region", { name: "노트 목록" })).getByRole("alert");
    // Above the rows, which keep the note's card count without the progress the day would give.
    const french = row("French");
    expect(notice.compareDocumentPosition(french) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(french).toHaveAccessibleName("French, 1장");
  });

  it("draws on the ground the streak: its count over a circle a day for the last seven days, a day with an answer met, a day without one missed, and today empty until its goal is reached; and the streak leaves the sky", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed(
      "cards",
      ...["a", "b"].map((front) => cardRow(`new-${front}`, "d-fr", front)),
      cardRow("done-e", "d-fr", "e"),
      cardRow("done-f", "d-fr", "f"),
    );
    postgrest.seed("cards", cardRow("due-g", "d-fr", "g"));
    postgrest.seed("card_memories", memoryRow("done-e", notDue), memoryRow("done-f", notDue));
    postgrest.seed("card_memories", memoryRow("due-g", due));
    // Yesterday two cards, and today one of the two reviews.
    postgrest.seed(
      "reviews",
      reviewRow("r-e1", "done-e", start - day, 6_000),
      reviewRow("r-f1", "done-f", start - day, 6_000),
      reviewRow("r-e2", "done-e", start - 3_600_000, 6_000),
    );
    await render(Today, {});

    const hero = screen.getByRole("region", { name: "오늘의 목표 4장" });
    expect(within(hero).queryByText(/일 연속/)).not.toBeInTheDocument();
    const week = screen.getByRole("region", { name: "1일 연속" });
    expect(hero.compareDocumentPosition(week) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(
      within(within(week).getByRole("heading", { name: "1일 연속" })).getByText("1"),
    ).toHaveClass("text-streak-number");
    // The bar chart and its total have left 홈.
    expect(within(week).queryByText(/지난 7일/)).not.toBeInTheDocument();
    const dots = within(week).getByRole("img");
    expect(dots).toHaveAccessibleName(
      /^(?:\S+요일, 안 함\. ){5}\S+요일, 채움\. 오늘, 아직 안 채움$/,
    );
    // The grass has grown by yesterday alone until today is met.
    expect(document.querySelector("[data-grass]")).toHaveAttribute("data-grass", "1");
    const days = [...dots.querySelectorAll("[data-day]")];
    expect(days.map((dot) => dot.getAttribute("data-day"))).toEqual([
      ...Array<string>(5).fill("missed"),
      "met",
      "missed",
    ]);
    expect(within(week).getByText("오늘").closest(".text-today-text")).not.toBeNull();
    expect(todayLine()).toBe("오늘의 목표 4장 · 1장 공부했어요");
    cleanup();

    // Control: with no study day, no day is met, on no streak.
    postgrest.rows.reviews = [];
    await render(Today, {});
    const empty = screen.getByRole("region", { name: "0일 연속" });
    expect(
      [...empty.querySelectorAll("[data-day]")].map((dot) => dot.getAttribute("data-day")),
    ).toEqual(Array<string>(7).fill("missed"));
  });

  it("agrees with the study page: a card answered 모른다 today is one to review, one answered 안다 not", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("a", "d-fr", "a"), cardRow("b", "d-fr", "b"));
    // Both were due; this morning a was answered 안다 and b 모른다, each now due tomorrow.
    const tomorrow = {
      stability: 1,
      difficulty: 5,
      lastReview: start - 3_600_000,
      due: start + day,
    };
    postgrest.seed("card_memories", memoryRow("a", tomorrow), memoryRow("b", tomorrow));
    postgrest.seed("reviews", reviewRow("r-a", "a", start - 3_600_000, 6_000), {
      ...reviewRow("r-b", "b", start - 3_600_000, 6_000),
      rating: "again",
    });
    await renderNotes();

    expect(rowNames()).toEqual([expect.stringContaining("볼 카드 1,")]);
    cleanup();

    await render(Study, { searchParams: Promise.resolve({ decks: uuidOf("d-fr") }) });
    await waitFor(() => {
      expect(screen.queryByText("카드를 불러오는 중이에요.")).not.toBeInTheDocument();
    });
    expect(screen.getByRole("group", { name: "앞면" })).toHaveTextContent("b");
  });

  it("opens 모두 학습 on Enter from the page, but not from a control", async () => {
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("fr-new", "d-fr", "chat"));
    await renderBoth();
    const study = screen.getByRole("link", { name: "공부하기" });
    const clicked = vi.spyOn(study, "click").mockImplementation(() => undefined);
    const user = userEvent.setup();

    expect(study).toHaveAttribute("aria-keyshortcuts", "Enter");
    // Control: Enter on another link is that link's own.
    row("French").focus();
    await user.keyboard("{Enter}");
    expect(clicked).not.toHaveBeenCalled();
    (document.activeElement as HTMLElement | null)?.blur();
    await user.keyboard("{Enter}");
    expect(clicked).toHaveBeenCalledOnce();
  });

  it("shows the first-run invitation in the sky, with no streak, when there is no note, under the profile button", async () => {
    const title = "첫 노트를 만들어 볼까요?";
    // Control: a user with one note sees the hero and the notes, and no invitation.
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
    postgrest.seed("card_memories", memoryRow("c-chat", notDue));
    await renderBoth();
    expect(screen.getByRole("heading", { level: 1, name: "노트" })).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: title })).not.toBeInTheDocument();
    cleanup();

    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    await render(Today, {});

    expect(screen.getByRole("heading", { level: 1, name: "알아몰라" })).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: title })).toHaveClass("text-title");
    const sky = screen.getByRole("region", { name: title });
    expect(sky).toHaveClass("bg-hero");
    expect(sky.querySelector('img[src*="knowno-thinking"]')).not.toBeNull();
    expect(screen.queryByRole("region", { name: /일 연속$/ })).not.toBeInTheDocument();
    // The one link is the profile button, which opens 설정: the mascot leads nowhere.
    expect(screen.getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual([
      "/account",
    ]);
    // The page's one way on, in the primary fill, opens 새 노트.
    const create = screen.getByRole("button", { name: "새 노트 만들기" });
    expect(create).toHaveClass("bg-primary");
    await userEvent.click(create);
    expect(screen.getByRole("textbox", { name: "노트 이름" })).toBeInTheDocument();
    cleanup();

    // Where the chat is offered, the mascot and the first note are 말랑이's (#722).
    chat.offered = true;
    await render(Today, {});
    expect(screen.getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual([
      "/account",
      "/assistant",
      "/assistant",
    ]);
    expect(screen.getByRole("link", { name: "말랑이와 첫 노트 만들기" })).toHaveClass("bg-primary");
    expect(screen.queryByRole("button", { name: "새 노트 만들기" })).not.toBeInTheDocument();
  });

  it("makes the mascot 말랑이's entry, its bubble saying how many cards it has ready while a proposal waits", async () => {
    chat.offered = true;
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
    postgrest.seed("card_memories", memoryRow("c-chat", due));
    await render(Today, {});
    // Nothing by default: the link is named for the chat alone.
    expect(screen.getByRole("link", { name: "말랑이와 대화하기" })).toHaveAttribute(
      "href",
      "/assistant",
    );
    cleanup();

    const cards = Array.from({ length: 12 }, (_, index) => ({
      id: `c${String(index)}`,
      card: { front: String(index), back: "뜻" },
    }));
    const store = (added: object | null) => {
      window.localStorage.setItem(
        "knowno.assistant",
        JSON.stringify({
          version: 1,
          owner: testUser.id,
          draft: "",
          turns: [
            {
              role: "assistant",
              id: "a1",
              text: "",
              citations: [],
              choice: null,
              ending: "ok",
              proposals: [
                {
                  proposal: {
                    id: "p1",
                    kind: "cards",
                    deck: { id: null, name: "영단어" },
                    groups: [{ id: "g1", title: "1단원", format: "text", cards }],
                  },
                  checked: { g1: cards.map((card) => card.id) },
                  added,
                },
              ],
            },
          ],
        }),
      );
    };
    store(null);
    await render(Today, {});
    // A substring: the link reads its own name, then the bubble's words.
    expect(
      screen.getByRole("link", { name: /^말랑이와 대화하기.*카드 12장 만들어 뒀어요$/ }),
    ).toBeInTheDocument();
    cleanup();

    // Where the chat is not offered, nothing says cards are ready.
    chat.offered = false;
    await render(Today, {});
    expect(screen.queryByText(/만들어 뒀어요/)).not.toBeInTheDocument();
    cleanup();
    chat.offered = true;

    // Control: once added, nothing is ready.
    store({ deck: { id: "d1", name: "영단어" }, count: 12 });
    await render(Today, {});
    expect(screen.getByRole("link", { name: "말랑이와 대화하기" })).toBeInTheDocument();
    window.localStorage.clear();
  });

  it("offers 말랑이's chat over the mascot once a day, its line by 홈's state, inside the link that opens the chat", async () => {
    chat.offered = true;
    window.localStorage.clear();
    const offered = async (words: string) => {
      const bubble = await screen.findByText(words, undefined, { timeout: 3000 });
      expect(bubble.closest("a")).toHaveAttribute("href", "/assistant");
      expect(bubble).toHaveAttribute("aria-hidden", "true");
    };
    // Cards left today: offered to make cards from what was learned.
    postgrest.seed("decks", deckRow("d-fr", "French"));
    postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
    postgrest.seed("card_memories", memoryRow("c-chat", due));
    await render(Today, {});
    await offered("오늘 배운 거, 같이 카드로 만들까요?");
    cleanup();

    // Control: the day is spent, so the next open of 홈 offers nothing.
    await render(Today, {});
    await new Promise((resolve) => setTimeout(resolve, 2000));
    expect(screen.queryByText("오늘 배운 거, 같이 카드로 만들까요?")).not.toBeInTheDocument();
    cleanup();

    // With no note, the plain line.
    window.localStorage.clear();
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    await render(Today, {});
    await offered("말랑이와 대화해요");
    window.localStorage.clear();
  }, 15_000);

  it("shows how to start in the sky when the notes hold no card, leading to the one note's 카드 추가 or to the notes", async () => {
    const title = "첫 카드를 만들어 볼까요?";
    postgrest.seed("decks", deckRow("d-fr", "French"));
    await render(Today, {});

    const hero = screen.getByRole("region", { name: title });
    expect(hero).toHaveClass("bg-hero");
    // No streak: the one way on is the page's.
    expect(screen.queryByRole("region", { name: /일 연속$/ })).not.toBeInTheDocument();
    // The thinking mascot, the mark itself, while nothing is done yet (ADR 0193).
    expect(hero.querySelector('img[src*="knowno-thinking"]')).not.toBeNull();
    // Its one action, the primary on the ground, opens the one note with its 카드 추가 sheet up.
    const add = screen.getByRole("link", { name: "카드 추가" });
    expect(add).toHaveClass("bg-primary");
    expect(add).toHaveAttribute("href", `/decks/${uuidOf("d-fr")}#adding`);
    cleanup();

    // With several notes, it leads to the 노트 page instead.
    postgrest.seed("decks", deckRow("d-de", "German"));
    await render(Today, {});
    expect(screen.getByRole("link", { name: "노트에서 카드 추가" })).toHaveAttribute(
      "href",
      "/decks",
    );
    cleanup();

    // Control: with a card in a note, the day shows.
    postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
    await render(Today, {});
    expect(screen.queryByRole("heading", { name: title })).not.toBeInTheDocument();
  });

  it("draws 홈 and the 노트 page in three sizes, the title, the body and the caption, in every state", async () => {
    const states: [string, () => void][] = [
      ["첫 노트를 만들어 볼까요?", () => undefined],
      [
        "첫 카드를 만들어 볼까요?",
        () => {
          postgrest.seed("decks", deckRow("d-fr", "French"));
        },
      ],
      [
        "오늘의 목표 1장",
        () => {
          postgrest.seed("decks", deckRow("d-fr", "French"));
          postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
        },
      ],
      [
        "오늘은 복습할 카드가 없어요",
        () => {
          postgrest.seed("decks", deckRow("d-fr", "French"));
          postgrest.seed("cards", cardRow("c-chat", "d-fr", "chat"));
          postgrest.seed("card_memories", memoryRow("c-chat", notDue));
        },
      ],
    ];
    for (const [state, seed] of states) {
      postgrest = new FakePostgrest();
      server.use(...postgrest.handlers);
      seed();
      await render(Today, {});
      // The state the seed asked for.
      expect(screen.getByRole("heading", { name: state })).toBeInTheDocument();
      expect({ state, sizes: typeSizesOf(document.body) }).toEqual({
        state,
        // Before a first card, 홈 is its title, its sentence, the profile's initial and one
        // action, and no week card: it draws no caption.
        sizes: state.startsWith("첫 ") ? [16, 26] : [13, 16, 26],
      });
      cleanup();
      await renderNotes();
      expect({ state, notes: typeSizesOf(document.body) }).toEqual({
        state,
        // With no note, the title and the one sentence at its size.
        notes: state === "첫 노트를 만들어 볼까요?" ? [28] : [13, 16, 28],
      });
      cleanup();
    }
  });
});
