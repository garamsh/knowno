import { cleanup, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

import { loadEngine } from "@/features/study";
import { cardRow, day, memoryRow, reviewRow, seedDeck, start, uuidOf } from "@/testing/library";
import { testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { Today } from "../../(shell)/_components/today";
import { Notes } from "../../(shell)/decks/_components/notes";
import { RecordContent } from "../../(shell)/record/_components/record";
import { Study } from "../_components/study";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));
vi.mock("next/server", async (original) => ({
  ...(await original<object>()),
  connection: () => Promise.resolve(),
  after: () => undefined,
}));

beforeAll(async () => {
  await loadEngine();
}, 30_000);

/** The answers given and each card's memory, which only an answer changes. */
describe("the stored answers and memories", () => {
  let postgrest: FakePostgrest;
  const user = userEvent.setup();
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
    seedDeck(postgrest, "deck", ["chat", "chien"]);
    postgrest.seed("cards", cardRow("due", "deck", "oiseau"), cardRow("later", "deck", "lapin"));
    for (const [index, [name, due]] of (
      [
        ["due", start - day],
        ["later", start + 9 * day],
      ] as const
    ).entries()) {
      const lastReview = start - 4 * day;
      const id = `0192a6f0-0000-7000-8000-00000000000${String(index)}`;
      postgrest.seed("reviews", reviewRow(id, name, lastReview, 1000));
      postgrest.seed(
        "card_memories",
        memoryRow(name, { stability: 4, difficulty: 5, lastReview, due }),
      );
    }
  });
  afterEach(() => {
    vi.useRealTimers();
  });

  const stored = () =>
    structuredClone({
      reviews: postgrest.rows.reviews,
      memories: postgrest.rows.card_memories,
      states: postgrest.rows.card_states,
    });

  const study = async () => {
    await render(Study, { searchParams: Promise.resolve({ decks: uuidOf("deck") }) });
    await screen.findByRole("progressbar");
  };

  /** Opens every page that reads them, the study page last and left on screen. */
  async function openPages() {
    for (const page of [Today, Notes, RecordContent]) {
      await render(page, {});
      cleanup();
    }
    await study();
  }

  /** Answers the card on screen and waits until its memory is stored. */
  async function answer() {
    const before = postgrest.rows.reviews.length;
    vi.setSystemTime(start + 1000);
    await user.keyboard("{ArrowRight}");
    await waitFor(() => {
      expect(postgrest.rows.reviews.length).toBe(before + 1);
    });
  }

  it("stay as they are while the pages are opened with no answer given", async () => {
    const before = stored();
    await openPages();
    expect(stored()).toEqual(before);
    // Control: an answer changes both.
    await answer();
    await waitFor(() => {
      expect(stored().memories).not.toEqual(before.memories);
    });
  });

  it("stay as they are over the daily minutes and goals an older build stored, which stop no page", async () => {
    postgrest.studySettings.set(testUser.id, {
      daily_minutes: 5,
      updated_at: new Date(start - day).toISOString(),
    });
    postgrest.seed("study_goals", {
      user_id: testUser.id,
      day: "2026-01-14",
      goal: 9,
      finished: 4,
      met: false,
      updated_at: new Date(start - day).toISOString(),
    });
    const before = stored();
    await openPages();
    expect(stored()).toEqual(before);
    expect(screen.getByRole("progressbar")).toBeInTheDocument();
  });
});
