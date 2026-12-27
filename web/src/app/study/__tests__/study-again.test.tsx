import { act, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { Activity } from "react";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import { PhotoImports } from "@/features/decks";
import { loadEngine } from "@/features/study";
import {
  cardRow,
  day,
  deckRow,
  reviewRow,
  seedDeck,
  side,
  start,
  memoryRow,
  uuidOf,
} from "@/testing/library";
import { supabaseUrl, testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";

import { Study } from "../_components/study";

vi.mock("next/headers", () => import("@/testing/next-headers"));

beforeAll(async () => {
  await loadEngine();
}, 30_000);

const iso = (time: number) => new Date(time).toISOString();
const minute = 60_000;

/** The current card's front, or null while none is asked. */
const front = () => screen.queryByRole("group", { name: "앞면" })?.textContent ?? null;
const session = () => screen.queryByRole("complementary", { name: "이번 학습" });
const progress = () => screen.getByRole("progressbar").getAttribute("aria-valuetext");

describe("the study page returned to", () => {
  let postgrest: FakePostgrest;
  let view: ReturnType<typeof render> | undefined;
  let page: React.ReactNode;
  // Each test's times are later than every earlier test's, as the store of the latest saved
  // answer outlives a test.
  let now = start;

  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    now += minute;
    vi.setSystemTime(now);
    window.localStorage.setItem("studyCoachShown", "true");
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    view = undefined;
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  /** Lets a second pass. */
  function later() {
    now += 1000;
    vi.setSystemTime(now);
  }

  /** Draws the page, the App Router hiding one it leaves in an Activity. */
  function draw(mode: "visible" | "hidden") {
    const tree = (
      <PhotoImports>
        <Activity mode={mode}>{page}</Activity>
      </PhotoImports>
    );
    if (view) view.rerender(tree);
    else view = render(tree);
  }

  /** Reads the page on the server. */
  async function read() {
    later();
    page = await Study({ searchParams: Promise.resolve({ decks: uuidOf("d1") }) });
    later();
  }

  /** Reads the page and shows it, as opening it, a return to it and a refresh do. */
  async function show() {
    await read();
    act(() => {
      draw("visible");
    });
  }

  const leave = () => {
    draw("hidden");
  };

  async function press(key: string) {
    later();
    await userEvent.setup().keyboard(key);
  }

  /** Waits until the server holds [reviews] answers and the browser no write still to send. */
  async function settled(reviews: number) {
    await waitFor(() => {
      expect(postgrest.rows.reviews).toHaveLength(reviews);
      // Unloading the page asks first while an answer is not saved.
      expect(window.dispatchEvent(new Event("beforeunload", { cancelable: true }))).toBe(true);
    });
  }

  /** Gives the deck's card [index] another front, as the editor's save does. */
  function edit(index: number, text: string) {
    const row = postgrest.rows.cards[index];
    if (!row) throw new Error(`the deck holds no card ${String(index)}`);
    row.front = side(text);
  }

  it("shows a card edited, one added, a lower daily goal and one deleted, saved while it was away", async () => {
    seedDeck(postgrest, "d1", ["apple"]);
    await show();
    expect([front(), progress()]).toEqual(["apple", "1장 중 0장 끝냄"]);

    leave();
    edit(0, "banana");
    await show();
    expect([front(), progress()]).toEqual(["banana", "1장 중 0장 끝냄"]);

    leave();
    postgrest.seed(
      "cards",
      ...Array.from({ length: 40 }, (_, index) => cardRow(`new${String(index)}`, "d1", "new", 0)),
    );
    await show();
    // The default 20 minutes take 19 of the 41 new cards.
    expect(progress()).toBe("19장 중 0장 끝냄");

    leave();
    // Five minutes take four new cards at the pace while too few answers are stored.
    postgrest.studySettings.set(testUser.id, { daily_minutes: 5, updated_at: iso(now) });
    await show();
    expect(progress()).toBe("4장 중 0장 끝냄");

    leave();
    postgrest.rows.cards = postgrest.rows.cards.slice(0, 1);
    await show();
    expect([front(), progress()]).toEqual(["banana", "1장 중 0장 끝냄"]);
  });

  it("goes on with the session when nothing but its own answers was saved, and starts again from what is stored after an edit", async () => {
    seedDeck(postgrest, "d1", ["un", "deux", "trois"]);
    await show();
    await press("{ArrowRight}");
    await settled(1);
    const waiting = front();

    leave();
    await show();
    expect([front(), progress()]).toEqual([waiting, "3장 중 1장 끝냄"]);
    expect(within(session() as HTMLElement).getAllByRole("button")).toHaveLength(1);

    leave();
    for (const index of [0, 1, 2]) edit(index, "edited");
    await show();
    // The answer counts, and its card is not asked again; the session's own list starts empty.
    expect([front(), progress()]).toEqual(["edited", "3장 중 1장 끝냄"]);
    expect(session()).not.toBeInTheDocument();
    await press("{ArrowRight}");
    await settled(2);
    await press("{ArrowRight}");
    await settled(3);
    expect(new Set(postgrest.rows.reviews.map((row) => row.card_id)).size).toBe(3);
  });

  it("goes on with the session when a card's sound only got another signed address", async () => {
    let signatures = 0;
    server.use(
      http.post(`${supabaseUrl}/storage/v1/object/sign/media`, async ({ request }) => {
        const { paths } = (await request.json()) as { paths: string[] };
        signatures += 1;
        const signedURL = (path: string) =>
          `/object/sign/media/${path}?token=${String(signatures)}`;
        return HttpResponse.json(
          paths.map((path) => ({ path, signedURL: signedURL(path), error: null })),
        );
      }),
    );
    seedDeck(postgrest, "d1", ["un", "deux"]);
    for (const row of postgrest.rows.cards) {
      row.back = [{ type: "audio", v: 1, payload: { media: "m1", duration_ms: 1250 } }];
    }
    await show();
    await press("{ArrowRight}");
    await settled(1);
    leave();
    await show();
    expect(signatures).toBe(2);
    expect(session()).toBeInTheDocument();
  });

  it("keeps an answer still being sent, then reads the page again and starts from it once it is saved", async () => {
    seedDeck(postgrest, "d1", ["un", "deux"]);
    await show();
    edit(0, "edited");
    edit(1, "edited");
    await read();
    // Answered before the page read above reaches the screen.
    const release = postgrest.hold("reviews");
    await press("{ArrowRight}");
    const waiting = front();
    act(() => {
      draw("visible");
    });
    expect(front()).toBe(waiting);
    expect(testRouter.refresh).not.toHaveBeenCalled();

    later();
    release();
    await settled(1);
    // That page was read before the answer was stored, so starting from it would ask its card again.
    await waitFor(() => {
      expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    });
    expect(front()).toBe(waiting);
    await show();
    expect([front(), progress()]).toEqual(["edited", "2장 중 1장 끝냄"]);
    await press("{ArrowRight}");
    await settled(2);
    expect(new Set(postgrest.rows.reviews.map((row) => row.card_id)).size).toBe(2);
  });

  it("keeps the session and its retry while an answer could not be saved", async () => {
    seedDeck(postgrest, "d1", ["un", "deux"]);
    await show();
    const mend = postgrest.fail("reviews", 503);
    await press("{ArrowRight}");
    const retry = await screen.findByRole("button", { name: "다시 시도" });
    const waiting = front();
    mend();
    leave();
    edit(0, "edited");
    edit(1, "edited");
    await show();
    expect(front()).toBe(waiting);

    later();
    await userEvent.setup().click(retry);
    await settled(1);
    // The plan was read before the answer was stored, so the page is read once more.
    await waitFor(() => {
      expect(testRouter.refresh).toHaveBeenCalledTimes(1);
    });
    expect(front()).toBe(waiting);
    await show();
    expect([front(), progress()]).toEqual(["edited", "2장 중 1장 끝냄"]);
    expect(postgrest.rows.reviews).toHaveLength(1);
  });

  it("leaves an open card open, and shows the edit once it is closed", async () => {
    seedDeck(postgrest, "d1", ["un", "deux"]);
    await show();
    await press("{ArrowRight}");
    await settled(1);
    await userEvent.setup().click(screen.getByRole("button", { name: "카드 전체 보기" }));
    const detail = screen.getByRole("dialog");
    edit(0, "edited");
    edit(1, "edited");
    await show();
    expect(detail).toBeInTheDocument();

    await press("{Escape}");
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(front()).toBe("edited");
  });

  it("keeps the finished screen when nothing was saved, and asks a card added since", async () => {
    seedDeck(postgrest, "d1", ["un"]);
    await show();
    await press("{ArrowRight}");
    await settled(1);
    expect(screen.getByRole("heading", { name: "오늘 목표를 채웠어요" })).toBeInTheDocument();
    leave();
    await show();
    expect(screen.getByRole("heading", { name: "오늘 목표를 채웠어요" })).toBeInTheDocument();

    leave();
    postgrest.seed("cards", cardRow("added", "d1", "cherry", 0));
    await show();
    expect(screen.queryByRole("heading", { level: 1 })).not.toBeInTheDocument();
    expect([front(), progress()]).toEqual(["cherry", "2장 중 1장 끝냄"]);
  });

  /** Four cards a day of a deck of six. */
  function seedPast() {
    seedDeck(
      postgrest,
      "d1",
      Array.from({ length: 6 }, (_, index) => `w${String(index)}`),
    );
    // Five minutes take four new cards at the pace while too few answers are stored.
    postgrest.studySettings.set(testUser.id, { daily_minutes: 5, updated_at: iso(now) });
  }

  /** Answers the cards from the session's [first] to its [last]. */
  async function study(first: number, last: number) {
    for (let count = first; count <= last; count += 1) {
      await press("{ArrowRight}");
      await settled(count);
    }
  }

  const finished = (name: string) => screen.findByRole("heading", { level: 1, name });

  it.each([
    ["the same day", 0],
    ["the next day", day],
  ])("asks the cards left once it is left finished and opened again %s", async (_, after) => {
    seedPast();
    await show();
    await study(1, 4);
    await finished("오늘 목표를 채웠어요");
    // Read again while the user looks at it, it stays.
    await show();
    await finished("오늘 목표를 채웠어요");

    leave();
    now += after;
    await show();
    expect(screen.queryByRole("heading", { level: 1 })).not.toBeInTheDocument();
    expect(front()).toMatch(/^w[45]$/);
    expect(session()).not.toBeInTheDocument();
    await study(5, 5);
    expect(new Set(postgrest.rows.reviews.map((row) => row.card_id)).size).toBe(5);
  });

  it("asks the new day's cards after 이어서 학습, which leads to the same address", async () => {
    seedPast();
    await show();
    await study(1, 3);
    now += day;
    await study(4, 4);
    await finished("이 노트는 다 했어요");
    const goOn = await screen.findByRole("link", { name: "이어서 학습" });
    expect(goOn).toHaveAttribute("href", `/study?decks=${uuidOf("d1")}`);
    await show();
    await finished("이 노트는 다 했어요");

    const user = userEvent.setup();
    const shown = screen.getByRole("link", { name: "이어서 학습" });
    // Opened in another tab, it leaves this one as it is.
    await user.keyboard("{Control>}");
    await user.click(shown);
    await user.keyboard("{/Control}");
    await show();
    await finished("이 노트는 다 했어요");

    await user.click(shown);
    await show();
    expect(screen.queryByRole("heading", { level: 1 })).not.toBeInTheDocument();
    expect(front()).toMatch(/^w[0-5]$/);
  });

  it("asks a new day's cards on a page left with none to study", async () => {
    postgrest.seed("decks", deckRow("d1", "d1"));
    postgrest.seed("cards", { ...cardRow("due", "d1", "tomorrow", 0) });
    postgrest.seed(
      "reviews",
      reviewRow("0192a6f0-0000-7000-8000-000000000001", "due", now - day, 1000),
    );
    postgrest.seed(
      "card_memories",
      memoryRow("due", { stability: 3, difficulty: 5, lastReview: now - day, due: now + day }),
    );
    await show();
    expect(screen.getByText("오늘은 학습할 카드가 없어요")).toBeInTheDocument();
    leave();
    now += day;
    await show();
    expect(front()).toBe("tomorrow");
  });

  it("does not ask again a card answered in another tab since", async () => {
    seedDeck(postgrest, "d1", ["un", "deux"]);
    await show();
    const asked = front();
    leave();
    const card = postgrest.rows.cards.find((row) =>
      JSON.stringify(row.front).includes(`"${asked ?? ""}"`),
    );
    postgrest.seed("reviews", { ...reviewRow("r", "x", now, 1000), card_id: card?.id });
    postgrest.seed("card_memories", {
      ...memoryRow("x", { stability: 3, difficulty: 5, lastReview: now, due: now + 3 * day }),
      card_id: card?.id,
    });
    await show();
    expect(front()).not.toBe(asked);
    expect(progress()).toBe("2장 중 1장 끝냄");
  });
});
