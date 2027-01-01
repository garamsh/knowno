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
import { supabaseUrl } from "@/testing/mocks/handlers";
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

  it("shows a card edited, many added and one deleted, saved while it was away", async () => {
    seedDeck(postgrest, "d1", ["apple"]);
    await show();
    expect([front(), progress()]).toEqual(["apple", "1장 중 0장"]);

    leave();
    edit(0, "banana");
    await show();
    expect([front(), progress()]).toEqual(["banana", "1장 중 0장"]);

    leave();
    postgrest.seed(
      "cards",
      ...Array.from({ length: 40 }, (_, index) => cardRow(`new${String(index)}`, "d1", "new", 0)),
    );
    await show();
    // A first day's goal is about five minutes of the 41 new cards.
    expect(progress()).toBe("19장 중 0장");

    leave();
    postgrest.rows.cards = postgrest.rows.cards.slice(0, 1);
    await show();
    expect([front(), progress()]).toEqual(["banana", "1장 중 0장"]);
  });

  it("goes on with the session when nothing but its own answers was saved, and starts again from what is stored after an edit", async () => {
    seedDeck(postgrest, "d1", ["un", "deux", "trois"]);
    await show();
    await press("{ArrowRight}");
    await settled(1);
    const waiting = front();

    leave();
    await show();
    expect([front(), progress()]).toEqual([waiting, "3장 중 1장"]);
    expect(within(session() as HTMLElement).getAllByRole("button")).toHaveLength(1);

    leave();
    for (const index of [0, 1, 2]) edit(index, "edited");
    await show();
    // The answer counts, and its card is not asked again; the session's own list starts empty.
    expect([front(), progress()]).toEqual(["edited", "3장 중 1장"]);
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
    expect([front(), progress()]).toEqual(["edited", "2장 중 1장"]);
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
    expect([front(), progress()]).toEqual(["edited", "2장 중 1장"]);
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

  const reached = () => screen.getByRole("heading", { level: 2, name: "오늘 목표 달성!" });

  it("keeps the reached goal's card when nothing was saved, and asks a card added since", async () => {
    seedDeck(postgrest, "d1", ["un"]);
    await show();
    // "모른다" meets the goal and leaves the card to be shown again.
    await press("{ArrowLeft}");
    await settled(1);
    expect(reached()).toBeInTheDocument();
    leave();
    await show();
    expect(reached()).toBeInTheDocument();

    leave();
    postgrest.seed("cards", cardRow("added", "d1", "cherry", 0));
    await show();
    expect(screen.queryByRole("heading", { name: "오늘 목표 달성!" })).not.toBeInTheDocument();
    expect(front()).toBe("cherry");
  });

  /** Answers the cards from the session's [first] to its [last]. */
  async function study(first: number, last: number) {
    for (let count = first; count <= last; count += 1) {
      await press("{ArrowRight}");
      await settled(count);
    }
  }

  const words = Array.from({ length: 6 }, (_, index) => `w${String(index)}`);
  const finished = () => screen.findByRole("heading", { level: 1, name: "4장 공부했어요!" });

  it.each([
    ["the same day", 0],
    ["the next day", day],
  ])("asks the cards left once it is left finished and opened again %s", async (_, after) => {
    seedDeck(postgrest, "d1", words);
    await show();
    await study(1, 4);
    await press("{Escape}");
    await finished();
    // Read again while the user looks at it, it stays.
    await show();
    await finished();

    leave();
    now += after;
    await show();
    expect(screen.queryByRole("heading", { level: 1 })).not.toBeInTheDocument();
    expect(front()).toMatch(/^w[0-5]$/);
    expect(session()).not.toBeInTheDocument();
  });

  it("starts from what is stored once it was left by 오늘은 여기까지", async () => {
    seedDeck(postgrest, "d1", ["un"]);
    await show();
    // "모른다" meets the goal and leaves the card to be shown again.
    await press("{ArrowLeft}");
    await settled(1);
    await userEvent.setup().click(screen.getByRole("link", { name: "오늘은 여기까지" }));
    leave();
    now += day;
    await show();
    expect(screen.queryByRole("heading", { name: "오늘 목표 달성!" })).not.toBeInTheDocument();
    expect(front()).toBe("un");
  });

  it("asks a new day's cards on a page left with every card seen today", async () => {
    postgrest.seed("decks", deckRow("d1", "d1"));
    postgrest.seed("cards", { ...cardRow("seen", "d1", "tomorrow", 0) });
    postgrest.seed("reviews", reviewRow("0192a6f0-0000-7000-8000-000000000001", "seen", now, 1000));
    postgrest.seed(
      "card_memories",
      memoryRow("seen", { stability: 3, difficulty: 5, lastReview: now, due: now + day }),
    );
    await show();
    expect(screen.getByRole("heading", { name: "카드를 모두 봤어요!" })).toBeInTheDocument();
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
    expect(progress()).toBe("2장 중 1장");
  });
});
