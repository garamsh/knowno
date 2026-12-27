import { cleanup, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { refresh } from "next/cache";
import { beforeAll, beforeEach, describe, expect, it, onTestFinished, vi } from "vitest";

import { cardRow, deckRow, uuidOf } from "@/testing/library";
import { testUser } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { FakePublishNote } from "@/testing/mocks/publish-note";
import { server } from "@/testing/mocks/server";
import { FakeStorage } from "@/testing/mocks/storage";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";

import { type DisplayNameRead, NoteSettings } from "../components/note-settings";
import { parseCardContent } from "../card-content";
import type { Card, CardId, Deck, DeckId } from "../library";
import { coverColumn, coverNames, covers } from "../cover";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

beforeAll(() => {
  URL.createObjectURL = () => "blob:picked";
  URL.revokeObjectURL = () => undefined;
});
let db: FakePostgrest;
let storage: FakeStorage;
let publishNote: FakePublishNote;
beforeEach(async () => {
  db = new FakePostgrest();
  storage = new FakeStorage(db);
  publishNote = new FakePublishNote(db);
  server.use(...db.handlers, ...storage.handlers, ...publishNote.handlers);
  setRequestCookies(await signedInCookies());
  testRouter.push.mockClear();
  testRouter.refresh.mockClear();
});

const french: Deck = {
  id: uuidOf("deck") as DeckId,
  name: "French",
  publication: "private" as const,
};

/** Renders 노트 설정 over [deck] and picks [item] from its menu. */
async function choose(
  item: string,
  {
    deck = french,
    cardCount = 2,
    displayName = { name: null },
    cards = [],
  }: { deck?: Deck; cardCount?: number; displayName?: DisplayNameRead; cards?: Card[] } = {},
) {
  await render(
    () => (
      <NoteSettings deck={deck} cardCount={cardCount} displayName={displayName} cards={cards} />
    ),
    {},
  );
  await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
  await userEvent.click(screen.getByRole("menuitem", { name: item }));
}

describe("노트 설정", () => {
  it("renames the note from 노트 이름 바꾸기, asking for a name when the field is emptied", async () => {
    db.seed("decks", deckRow("deck", "French"));
    await choose("이름 바꾸기");
    const sheet = within(screen.getByRole("dialog", { name: "노트 이름 바꾸기" }));
    const field = sheet.getByRole("textbox", { name: "노트 이름" });
    expect(field).toHaveValue("French");
    await userEvent.clear(field);
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    expect(sheet.getByRole("alert")).toHaveTextContent("이름을 입력해 주세요");
    await userEvent.type(field, "Français");
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    expect(db.rows.decks[0]).toMatchObject({ name: "Français" });
    // The rename's refresh re-renders the note in its response, and nothing renders it again.
    expect(refresh).toHaveBeenCalledOnce();
    expect(testRouter.refresh).not.toHaveBeenCalled();
  });

  it("previews the cover chosen in 노트 꾸미기 and stores it, offering no photo", async () => {
    db.seed("decks", deckRow("deck", "French"));
    await choose("노트 꾸미기");
    const dialog = screen.getByRole("dialog", { name: "노트 꾸미기" });
    const sheet = within(dialog);
    expect(
      within(sheet.getByRole("group", { name: "표지" }))
        .getAllByRole("radio")
        .map((radio) => radio.getAttribute("aria-label")),
    ).toEqual(covers.map((cover) => coverNames[cover]));
    expect(sheet.getByRole("radio", { name: "낱말카드" })).toBeChecked();
    expect(sheet.queryByText(/사진|앨범/)).not.toBeInTheDocument();

    await userEvent.click(sheet.getByRole("radio", { name: "달팽이" }));
    // The first cover drawn is the preview, over the choices.
    expect(
      dialog.querySelector<HTMLElement>(".cover")?.style.getPropertyValue("--cover-column"),
    ).toBe(coverColumn("snail"));
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    await waitFor(() => {
      expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });
    expect(db.rows.decks[0]).toMatchObject({ icon: "cover:snail" });
  });

  it("says under the covers that storing the choice failed, and stays open", async () => {
    await choose("노트 꾸미기");
    const sheet = within(screen.getByRole("dialog", { name: "노트 꾸미기" }));
    await userEvent.click(sheet.getByRole("radio", { name: "달팽이" }));
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    expect(await sheet.findByRole("alert")).toHaveTextContent(
      "이 노트는 삭제됐어요. 다른 노트를 골라 주세요.",
    );
  });

  it("starts 노트 꾸미기 on the photo of before the covers, which 사진 삭제 removes from the preview and the note, leading to the covers", async () => {
    const photo = uuidOf("photo");
    db.seed("decks", { ...deckRow("deck", "French"), image_media_id: photo, icon: "music" });
    db.rows.media.push({ user_id: testUser.id, id: photo });
    storage.seed(`${testUser.id}/${photo}`);
    await choose("노트 꾸미기", {
      deck: { ...french, icon: "music", imageUrl: "https://signed/photo" },
    });
    const dialog = screen.getByRole("dialog", { name: "노트 꾸미기" });
    const sheet = within(dialog);
    expect(dialog.querySelector("[style*='background-image']")).toHaveStyle({
      backgroundImage: 'url("https://signed/photo")',
    });
    expect(sheet.queryByRole("group", { name: "표지" })).not.toBeInTheDocument();
    await userEvent.click(sheet.getByRole("button", { name: "사진 삭제" }));
    expect(dialog.querySelector("[style*='background-image']")).toBeNull();
    // The cover of the icon the note stored before the covers.
    expect(sheet.getByRole("radio", { name: "장구" })).toBeChecked();
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    // The note is written first and the photo's file removed after, so the file is waited on too.
    await waitFor(() => {
      expect(db.rows.decks[0]).toMatchObject({ image_media_id: null, icon: "music" });
      expect(storage.objects.size).toBe(0);
    });
  });

  it("asks for a display name the first time, and publishes once the agreement is checked, saying so", async () => {
    db.seed("decks", deckRow("deck", "French"));
    await choose("노트 공개");
    const sheet = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    expect(
      sheet.getByText("공개한 노트에 이 이름이 표시돼요. 이메일은 표시되지 않아요."),
    ).toBeInTheDocument();
    const publish = sheet.getByRole("button", { name: "공개" });
    expect(publish).toBeDisabled();
    await userEvent.click(
      sheet.getByRole("checkbox", {
        name: "부적절하거나 저작권을 침해하는 내용은 공개하지 않을게요",
      }),
    );
    await userEvent.type(sheet.getByRole("textbox", { name: "공개 이름" }), "가");
    await userEvent.click(publish);
    expect(sheet.getByText("2~20자로 입력해 주세요")).toBeInTheDocument();
    expect(db.rows.decks[0]).toMatchObject({ visibility: "private" });

    await userEvent.type(sheet.getByRole("textbox", { name: "공개 이름" }), "람");
    await userEvent.type(sheet.getByRole("textbox", { name: "설명 (선택)" }), "토익 단어");
    await userEvent.click(publish);
    expect(await screen.findByRole("status")).toHaveTextContent("노트를 공개했어요");
    expect(db.rows.decks[0]).toMatchObject({ visibility: "public", description: "토익 단어" });
    expect(db.rows.profiles).toEqual([expect.objectContaining({ display_name: "가람" })]);
  });

  it("asks for no name once the user has one, against a user with none", async () => {
    db.seed("decks", deckRow("deck", "French"));
    await choose("노트 공개", { displayName: { name: "가람" } });
    const sheet = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    expect(sheet.queryByRole("textbox", { name: "공개 이름" })).not.toBeInTheDocument();
    await userEvent.click(sheet.getByRole("checkbox"));
    await userEvent.click(sheet.getByRole("button", { name: "공개" }));
    expect(await screen.findByRole("status")).toHaveTextContent("노트를 공개했어요");
    expect(db.rows.profiles).toEqual([]);
  });

  it("says a note publish-note has not made public is not yet, keeps the sheet open and the snack bar silent, against one it made public", async () => {
    db.seed("decks", deckRow("deck", "French"));
    publishNote.state = "checking";
    await choose("노트 공개", { displayName: { name: "가람" } });
    const sheet = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    await userEvent.click(sheet.getByRole("checkbox"));
    await userEvent.click(sheet.getByRole("button", { name: "공개" }));
    expect(await sheet.findByText("노트를 확인하고 있어요. 확인이 끝나면 공개돼요.")).toBeVisible();
    expect(screen.queryByText("노트를 공개했어요")).not.toBeInTheDocument();
    expect(db.rows.decks[0]).toMatchObject({ visibility: "private" });
    await userEvent.click(sheet.getByRole("button", { name: "확인" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();

    publishNote.state = "public";
    await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
    await userEvent.click(screen.getByRole("menuitem", { name: "노트 공개" }));
    const again = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    await userEvent.click(again.getByRole("checkbox"));
    await userEvent.click(again.getByRole("button", { name: "공개" }));
    expect(await screen.findByRole("status")).toHaveTextContent("노트를 공개했어요");
    expect(db.rows.decks[0]).toMatchObject({ visibility: "public" });
  });

  it("shows the reason it is given for a refused note in the publish sheet, none for a note given none", async () => {
    db.seed("decks", { ...deckRow("deck", "French"), publication: "refused" });
    await render(
      () => (
        <NoteSettings
          deck={{ ...french, publication: "refused" }}
          cardCount={2}
          displayName={{ name: "가람" }}
          refusal="전화번호가 들어 있어서 공개할 수 없어요."
          cards={[]}
        />
      ),
      {},
    );
    await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
    await userEvent.click(screen.getByRole("menuitem", { name: "노트 공개" }));
    const sheet = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    expect(sheet.getByText("전화번호가 들어 있어서 공개할 수 없어요.")).toBeVisible();
    cleanup();

    await choose("노트 공개", { displayName: { name: "가람" } });
    const plain = within(screen.getByRole("dialog", { name: '"French" 공개' }));
    expect(plain.queryByText(/공개할 수 없어요/)).not.toBeInTheDocument();
    expect(db.requests).not.toContain("POST rpc/my_deck_screening");
  });

  it("offers 비공개로 전환 for a note being checked, against one refused", async () => {
    db.seed("decks", {
      ...deckRow("deck", "French"),
      publication: "checking",
      visibility: "public",
    });
    await render(
      () => (
        <NoteSettings
          deck={{ ...french, publication: "checking" }}
          cardCount={2}
          displayName={{ name: "가람" }}
          cards={[]}
        />
      ),
      {},
    );
    await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
    expect(screen.getByRole("menuitem", { name: "비공개로 전환" })).toBeVisible();
    expect(screen.queryByRole("menuitem", { name: "노트 공개" })).not.toBeInTheDocument();
    cleanup();
    await choose("노트 공개", { deck: { ...french, publication: "refused" } });
    expect(screen.queryByRole("menuitem", { name: "비공개로 전환" })).not.toBeInTheDocument();
  });

  it("makes a published note private at once from 비공개로 전환, saying so", async () => {
    db.seed("decks", deckRow("deck", "French", false, "public"));
    await choose("비공개로 전환", { deck: { ...french, publication: "public" } });
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(await screen.findByRole("status")).toHaveTextContent("노트를 비공개로 전환했어요");
    expect(db.rows.decks[0]).toMatchObject({ visibility: "private" });
  });

  it("asks before deleting, naming the note and its cards, keeps it on 취소, and opens the 노트 page once deleted", async () => {
    db.seed("decks", deckRow("deck", "French"));
    db.seed("cards", cardRow("a", "deck", "a"), cardRow("b", "deck", "b"));
    await choose("노트 삭제");
    const question = screen.getByRole("dialog", { name: '"French" 노트를 삭제할까요?' });
    expect(question).toHaveTextContent("카드 2장도 함께 삭제돼요.");
    const buttons = within(question).getAllByRole("button");
    expect(
      buttons.map((button) => button.getAttribute("aria-label") ?? button.textContent),
    ).toEqual(["닫기", "취소", "삭제"]);
    expect(buttons.at(-1)).toHaveClass("bg-dont-know-text", "text-on-dont-know-text");
    await userEvent.click(within(question).getByRole("button", { name: "취소" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(db.rows.decks[0]).toMatchObject({ deleted_at: null });

    await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
    await userEvent.click(screen.getByRole("menuitem", { name: "노트 삭제" }));
    await userEvent.click(
      within(screen.getByRole("dialog", { name: '"French" 노트를 삭제할까요?' })).getByRole(
        "button",
        { name: "삭제" },
      ),
    );
    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledWith("/decks");
    });
    expect(db.rows.decks[0]?.deleted_at).not.toBeNull();
    expect(db.rows.cards.every((row) => row.deleted_at !== null)).toBe(true);
  });

  it("says a note with no card holds none in the question", async () => {
    db.seed("decks", deckRow("deck", "French"));
    await choose("노트 삭제", { cardCount: 0 });
    expect(screen.getByRole("dialog", { name: '"French" 노트를 삭제할까요?' })).toHaveTextContent(
      "이 노트에는 카드가 없어요.",
    );
  });

  it("downloads the cards as Anki's plain text from Anki로 내보내기 and says what it wrote", async () => {
    const stored = (...cells: unknown[]) => {
      const content = parseCardContent({
        front: cells,
        back: [],
        template: "free",
        templateVersion: 2,
      });
      if (!content) throw new Error("the cells did not parse");
      return { id: "c" as CardId, deckId: french.id, createdAt: 0, ...content };
    };
    onTestFinished(() => {
      vi.restoreAllMocks();
    });
    const written: Blob[] = [];
    vi.spyOn(URL, "createObjectURL").mockImplementation((blob) => {
      written.push(blob as Blob);
      return "blob:picked";
    });
    const named: string[] = [];
    vi.spyOn(HTMLAnchorElement.prototype, "click").mockImplementation(function (
      this: HTMLAnchorElement,
    ) {
      named.push(this.download);
    });
    const photo = {
      type: "image",
      v: 2,
      id: "p",
      payload: { media: "m", width: 1, height: 1, boxes: [], side: "front" },
    };
    await choose("Anki로 내보내기", {
      cards: [
        stored({ type: "text", v: 3, id: "t", payload: { front: "**a**", back: "b" } }),
        stored(photo),
      ],
    });

    expect(await written[0]?.text()).toContain("Basic\tFrench\t<b>a</b>\tb\n");
    expect(named).toEqual(["French.txt"]);
    expect(screen.getByRole("status")).toHaveTextContent(
      "카드 1장을 내보냈어요. 1장은 글이 없어 뺐어요",
    );
  });

  it("offers no export for a note with no card", async () => {
    await render(
      () => <NoteSettings deck={french} cardCount={0} displayName={{ name: null }} />,
      {},
    );
    await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));

    expect(screen.getByRole("menuitem", { name: "노트 삭제" })).toBeInTheDocument();
    expect(screen.queryByRole("menuitem", { name: "Anki로 내보내기" })).not.toBeInTheDocument();
  });
});
