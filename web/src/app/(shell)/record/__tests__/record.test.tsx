import { cleanup, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { cardRow, day, deckRow, reviewRow, start, uuidOf } from "@/testing/library";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { RecordContent } from "../_components/record";

vi.mock("next/headers", () => import("@/testing/next-headers"));
const push = vi.fn();
vi.mock("next/navigation", () => ({ useRouter: () => ({ push }) }));

/** A review of [card] [ago] before [start], "안다" unless [know] is false. */
function answer(id: string, card: string, ago: number, know = true) {
  return { ...reviewRow(id, card, start - ago, 6000), rating: know ? "good" : "again" };
}

describe("the 분석 page", () => {
  let postgrest: FakePostgrest;
  beforeEach(async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    setRequestCookies(await signedInCookies());
    postgrest = new FakePostgrest();
    server.use(...postgrest.handlers);
  });
  afterEach(() => {
    window.history.replaceState(null, "", "/");
    vi.useRealTimers();
  });

  /**
   * A note of ten cards answered on each of the last five study days, a card's first answer the
   * earliest: cards 0 to 3 not known on each of the four reviews, the rest known, so the note has
   * 40 scheduled reviews with 24 known.
   */
  function seedMissed() {
    const cards = Array.from({ length: 10 }, (_, index) => `c${String(index)}`);
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", ...cards.map((card) => cardRow(card, "deck", `front ${card}`)));
    postgrest.seed(
      "reviews",
      ...cards.flatMap((card, index) =>
        [8, 4, 3, 2, 1].map((ago) =>
          answer(`${card}-${String(ago)}`, card, ago * day, ago === 8 || index > 3),
        ),
      ),
    );
  }

  it("names the note often missed with its share rounded down, and the cards often missed", async () => {
    seedMissed();
    await render(RecordContent, {});

    expect(screen.getByText("French에서 가장 자주 틀렸어요")).toBeInTheDocument();
    const stuck = screen.getByRole("region", { name: "자주 막히는 노트" });
    expect(stuck).toHaveTextContent("French맞힌 비율 60%");
    expect(within(stuck).getByRole("link", { name: "공부하기" })).toHaveAttribute(
      "href",
      `/study?decks=${uuidOf("deck")}`,
    );
    const wrong = screen.getByRole("region", { name: "자주 틀리는 카드" });
    expect(within(wrong).getAllByRole("listitem")).toHaveLength(3);
    expect(wrong).toHaveTextContent("4번 틀림");

    await userEvent.click(within(wrong).getByRole("button", { name: "4장 모두 보기" }));
    const all = screen.getByRole("dialog", { name: "자주 틀리는 카드" });
    expect(within(all).getAllByRole("listitem")).toHaveLength(4);
  });

  it("says it is still learning until a note has reviews enough, and hides what is empty", async () => {
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", cardRow("a", "deck", "chat"), cardRow("b", "deck", "chien"));
    postgrest.seed("reviews", answer("a1", "a", day));
    await render(RecordContent, {});

    expect(screen.getByText("아직 알아 가는 중이에요")).toBeInTheDocument();
    expect(screen.queryByRole("region", { name: "자주 막히는 노트" })).toBeNull();
    expect(screen.queryByRole("region", { name: "자주 틀리는 카드" })).toBeNull();
    const remembered = screen.getByRole("region", { name: "지금 기억하는 카드" });
    expect(remembered).toHaveTextContent("배운 카드 1장 중");
    expect(remembered).not.toHaveTextContent("익힘");
    // The first week: this week's days, and no calendar or best streak yet.
    const studied = screen.getByRole("region", { name: "공부한 날" });
    expect(within(studied).getAllByRole("listitem")).toHaveLength(7);
    expect(within(studied).queryByRole("button", { name: "달력 보기" })).toBeNull();
    expect(studied).not.toHaveTextContent("가장 길게");
  });

  it("ends the streak at a day whose goal was not met", async () => {
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", cardRow("a", "deck", "chat"));
    postgrest.seed("reviews", ...[0, 1, 2].map((ago) => answer(`a${String(ago)}`, "a", ago * day)));
    // Two days before the 15th of January.
    postgrest.seed("study_goals", {
      day: "2026-01-13",
      goal: 2,
      finished: 1,
      met: false,
      updated_at: new Date(start).toISOString(),
    });
    await render(RecordContent, {});

    // Three days in a row hold an answer; today and yesterday count.
    const studied = screen.getByRole("region", { name: "공부한 날" });
    expect(studied).toHaveTextContent("2일");
    expect(studied).not.toHaveTextContent("3일");
  });

  it("opens a calendar of the study days, month by month, after the first week", async () => {
    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", cardRow("a", "deck", "chat"));
    postgrest.seed("reviews", answer("a1", "a", 20 * day), answer("a2", "a", day));
    await render(RecordContent, {});

    const studied = screen.getByRole("region", { name: "공부한 날" });
    expect(
      within(studied).getByRole("img", { name: "최근 26주 동안 2일 공부했어요" }),
    ).toBeVisible();
    await userEvent.click(within(studied).getByRole("button", { name: "달력 보기" }));
    const calendar = screen.getByRole("dialog", { name: "공부한 날" });
    await userEvent.click(within(calendar).getByRole("button", { name: "1월 14일 1장" }));
    expect(calendar).toHaveTextContent("카드 1장 · 0분");
    expect(within(calendar).getByRole("button", { name: "다음 달" })).toBeDisabled();
    await userEvent.click(within(calendar).getByRole("button", { name: "이전 달" }));
    expect(calendar).toHaveTextContent("2025년 12월");
  });

  it("says nothing was studied, with a way to start only where there is a card", async () => {
    await render(RecordContent, {});
    expect(screen.getByText("아직 공부한 기록이 없어요")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "공부하기" })).toBeNull();
    cleanup();

    postgrest.seed("decks", deckRow("deck", "French"));
    postgrest.seed("cards", cardRow("a", "deck", "chat"));
    await render(RecordContent, {});
    await userEvent.click(screen.getByRole("button", { name: "공부하기" }));
    expect(push).toHaveBeenCalledWith(expect.stringMatching(/^\/study\?decks=./));
  });

  it("shows the failure where the answers cannot be read", async () => {
    postgrest.fail("reviews", 500);
    await render(RecordContent, {});
    expect(screen.queryByRole("region", { name: "공부한 날" })).toBeNull();
    expect(screen.getByRole("button", { name: /다시/ })).toBeInTheDocument();
  });
});
