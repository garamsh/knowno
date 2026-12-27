import { screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { FakePostgrest } from "@/testing/mocks/postgrest";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { addByHand } from "@/testing/add-by-hand";
import { render } from "@/testing/render";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";

import { NotesMenu } from "../components/notes-menu";
import { coverColumn, coverOf, covers } from "../cover";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

let db: FakePostgrest;
beforeEach(async () => {
  db = new FakePostgrest();
  server.use(...db.handlers);
  setRequestCookies(await signedInCookies());
  testRouter.push.mockClear();
});

/** Opens 새 노트 from the 노트 page's "새 노트" and names the note [name]. */
async function newNote(name: string) {
  await render(() => <NotesMenu />, {});
  await addByHand("노트 메뉴");
  const sheet = within(screen.getByRole("dialog", { name: "새 노트" }));
  await userEvent.type(sheet.getByRole("textbox", { name: "노트 이름" }), name);
  return sheet;
}

describe("새 노트", () => {
  it("opens on the cover it will make, then 노트 이름 in its group with its hint, then the covers, and no photo", async () => {
    await render(() => <NotesMenu />, {});
    await addByHand("노트 메뉴");
    const dialog = screen.getByRole("dialog", { name: "새 노트" });
    const sheet = within(dialog);

    // No sheet of ways to start comes first: 새 노트 is the note's own screen.
    expect(sheet.queryByRole("button", { name: "직접 입력" })).not.toBeInTheDocument();
    const name = sheet.getByRole("textbox", { name: "노트 이름" });
    // Focused once the dialog is open; e2e/home.spec.ts checks it past a browser's focusing steps.
    expect(name).toHaveFocus();
    expect(name).toHaveAttribute("placeholder", "예: 토익 단어");
    expect(name).toHaveClass("bg-ground");
    expect(name.parentElement).toHaveClass("rounded-group", "bg-surface", "px-4", "py-4");
    expect(within(sheet.getByRole("group", { name: "표지" })).getAllByRole("radio")).toHaveLength(
      covers.length,
    );
    expect(sheet.queryByText(/사진|앨범/)).not.toBeInTheDocument();
    // The preview is the cover over the name, muted until one is typed.
    expect(sheet.getByText("노트 이름", { selector: "span" })).toHaveClass("text-muted");
    await userEvent.type(name, "화학 기초");
    expect(sheet.getByText("화학 기초")).toHaveClass("text-ink");
  });

  it("previews the cover the name says and the one chosen over it, and stores the choice with the note on 저장, opening it", async () => {
    const sheet = await newNote("화학 기초");
    const preview = () =>
      sheet
        .getByText("화학 기초", { selector: "span" })
        .parentElement?.querySelector<HTMLElement>(".cover")
        ?.style.getPropertyValue("--cover-column");
    expect(preview()).toBe(coverColumn("candle"));
    expect(sheet.getByRole("radio", { name: "양초" })).toBeChecked();
    await userEvent.click(sheet.getByRole("radio", { name: "달팽이" }));
    expect(preview()).toBe(coverColumn("snail"));
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));

    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    expect(db.rows.decks).toEqual([
      expect.objectContaining({ name: "화학 기초", icon: "cover:snail" }),
    ]);
    const id = String(db.rows.decks[0]?.id);
    expect(testRouter.push).toHaveBeenCalledWith(`/decks/${id}`);
  });

  it("makes a note of no known subject with the cover its preview showed, and stores none", async () => {
    const sheet = await newNote("3단원");
    const shown = sheet.getAllByRole("radio").find((radio) => radio.matches(":checked"));
    await userEvent.click(sheet.getByRole("button", { name: "저장" }));
    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    const [made] = db.rows.decks;
    expect(made).not.toHaveProperty("icon");
    expect(shown).toHaveAttribute("value", coverOf({ id: String(made?.id), name: "3단원" }));
  });

  it("opens the note with its 카드 추가 sheet up on 저장하고 카드 추가", async () => {
    const sheet = await newNote("토익");
    await userEvent.click(sheet.getByRole("button", { name: "저장하고 카드 추가" }));

    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    const id = String(db.rows.decks[0]?.id);
    expect(testRouter.push).toHaveBeenCalledWith(`/decks/${id}?adding=1`);
  });

  it("lays 저장 and 저장하고 카드 추가 out as a pair whose first is sized to its label", async () => {
    const sheet = await newNote("토익");
    const save = sheet.getByRole("button", { name: "저장" });
    const pair = save.parentElement;
    // jsdom lays nothing out, so the pair's columns are read from its classes; the e2e spec
    // measures the labels' lines at 390 px.
    expect(pair).toHaveClass("grid", "grid-cols-[auto_minmax(0,1fr)]");
    expect(pair).toContainElement(sheet.getByRole("button", { name: "저장하고 카드 추가" }));
  });
});
