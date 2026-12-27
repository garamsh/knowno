import { fireEvent, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { deckRow, uuidOf } from "@/testing/library";
import { addByHand } from "@/testing/add-by-hand";
import { render } from "@/testing/render";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { supabaseUrl } from "@/testing/mocks/handlers";
import { setRequestCookies } from "@/testing/next-headers";
import { signedInCookies } from "@/testing/session";
import { AuthoringButton } from "../components/authoring-button";
import { NoteSettings } from "../components/note-settings";
import { parseDeckId } from "../library";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));
let db: FakePostgrest;
beforeEach(async () => {
  db = new FakePostgrest();
  db.seed("decks", deckRow("deck", "단어장"));
  server.use(
    ...db.handlers,
    http.post(`${supabaseUrl}/rest/v1/rpc/extraction_allowance`, () =>
      HttpResponse.json([{ photo_limit: 10, used: 2, period: "month" }]),
    ),
  );
  setRequestCookies(await signedInCookies());
});
const deckId = parseDeckId(uuidOf("deck"));
if (!deckId) throw new Error("fixture deck id");
const deck = { id: deckId, name: "단어장", publication: "private" as const };

describe("authoring from the page", () => {
  it("closes a pristine draft directly and confirms dirty dismissal without losing a kept draft", async () => {
    await render(
      () => (
        <>
          <AuthoringButton deck={deck} />
          <NoteSettings deck={deck} cardCount={0} displayName={{ name: null }} />
        </>
      ),
      {},
    );
    await addByHand();
    await userEvent.click(screen.getByRole("button", { name: "직접 입력" }));
    await userEvent.click(screen.getByRole("button", { name: "닫기" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    await addByHand();
    await userEvent.click(screen.getByRole("button", { name: "직접 입력" }));
    await userEvent.type(screen.getByRole("textbox", { name: "앞면" }), "draft");
    fireEvent(screen.getByRole("dialog"), new Event("cancel", { cancelable: true }));
    expect(screen.getByRole("heading", { name: "작성 중인 카드를 버릴까요?" })).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: "계속 쓰기" }));
    expect(screen.getByRole("textbox", { name: "앞면" })).toHaveValue("draft");
    await userEvent.click(screen.getByRole("button", { name: "닫기" }));
    await userEvent.click(screen.getByRole("button", { name: "버리기" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(db.rows.cards).toHaveLength(0);
  });

  it("keeps a manual draft after a failed save, then saves meanings and labels once", async () => {
    await render(
      () => (
        <>
          <AuthoringButton deck={deck} />
          <NoteSettings deck={deck} cardCount={0} displayName={{ name: null }} />
        </>
      ),
      {},
    );
    await addByHand();
    await userEvent.click(screen.getByRole("button", { name: "직접 입력" }));
    await userEvent.click(screen.getByRole("button", { name: "1번째 칸 메뉴" }));
    await userEvent.click(screen.getByRole("menuitem", { name: "삭제" }));
    await userEvent.click(screen.getByRole("button", { name: "+ 칸 추가" }));
    await userEvent.click(screen.getByRole("button", { name: "단어" }));
    await userEvent.type(screen.getByRole("textbox", { name: "단어" }), "apple");
    await userEvent.type(screen.getByRole("textbox", { name: "뜻" }), "사과");
    await userEvent.type(screen.getByRole("textbox", { name: "라벨" }), "명");
    const release = db.fail("cards", 400);
    await userEvent.click(screen.getByRole("button", { name: "저장" }));
    expect(await screen.findByRole("alert")).toHaveTextContent("카드를 저장하지 못했어요");
    expect(screen.getByRole("textbox", { name: "단어" })).toHaveValue("apple");
    release();
    await userEvent.dblClick(screen.getByRole("button", { name: "저장" }));
    await waitFor(() => {
      expect(db.rows.cards).toHaveLength(1);
    });
    expect(db.rows.cards[0]).toMatchObject({ template: "free", template_version: 2, back: [] });
    expect(db.rows.cards[0]?.front).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          type: "senses",
          v: 2,
          payload: {
            term: "apple",
            ask: "term",
            senses: [
              {
                labels: [{ kind: "part_of_speech", category: "noun", text: "명" }],
                meaning: "사과",
                examples: [],
              },
            ],
          },
        }),
      ]),
    );
  });
  it("opens nothing when the picker is cancelled, and keeps the choices usable", async () => {
    await render(
      () => (
        <>
          <AuthoringButton deck={deck} />
          <NoteSettings deck={deck} cardCount={0} displayName={{ name: null }} />
        </>
      ),
      {},
    );
    await addByHand();
    await userEvent.click(screen.getByRole("button", { name: "사진" }));
    const picker = screen.getByLabelText("앨범에서 고르기", { selector: "input" });
    fireEvent.change(picker, { target: { files: [] } });
    expect(screen.getByRole("heading", { name: "사진" })).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: /^사진 \d+장$/u })).not.toBeInTheDocument();
    expect(picker).toBeEnabled();
    fireEvent(screen.getByRole("dialog"), new Event("cancel", { cancelable: true }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(db.rows.cards).toHaveLength(0);
  });
});
