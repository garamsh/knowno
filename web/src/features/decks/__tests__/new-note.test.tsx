import { act, fireEvent, screen, waitFor, within } from "@testing-library/react";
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
import { coverColumn, coverLine, coverOf, covers } from "../cover";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/cache", () => ({ refresh: vi.fn() }));

let db: FakePostgrest;
beforeEach(async () => {
  db = new FakePostgrest();
  server.use(...db.handlers);
  setRequestCookies(await signedInCookies());
  testRouter.push.mockClear();
});

/** Opens 새 노트 from the 노트 page's "새 노트". */
async function open() {
  await render(() => <NotesMenu />, {});
  await addByHand("노트 메뉴");
  return screen.getByRole("dialog", { name: "새 노트" });
}

const field = () => screen.getByRole("textbox", { name: "노트 이름" });
const make = () => screen.getByRole("button", { name: "만들기" });

/** The column of the one cover [dialog] shows over the name. */
const shown = (dialog: HTMLElement) =>
  dialog.querySelector<HTMLElement>(".cover")?.style.getPropertyValue("--cover-column");

/** Names the note [name] at once, and calls [at] with what moves the clock on by milliseconds. */
function typeAt(name: string, at: (wait: (milliseconds: number) => void) => void) {
  vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout"] });
  try {
    fireEvent.change(field(), { target: { value: name } });
    at((milliseconds) => {
      act(() => {
        vi.advanceTimersByTime(milliseconds);
      });
    });
  } finally {
    // Before the sheet closes, whose step back in the history waits on the real clock.
    vi.useRealTimers();
  }
}

/** Opens the covers and presses the one named [name]. */
async function chooseCover(name: string) {
  await userEvent.click(screen.getByRole("button", { name: "표지 바꾸기" }));
  await userEvent.click(screen.getByRole("button", { name }));
}

describe("새 노트", () => {
  it("opens on its cover unpainted and the name focused, with 만들기 waiting for a name", async () => {
    const dialog = await open();
    // Focused once the dialog is open; e2e/home.spec.ts checks it past a browser's focusing steps.
    expect(field()).toHaveFocus();
    expect(dialog.querySelectorAll(".cover")).toHaveLength(1);
    expect(screen.queryByRole("group", { name: "표지" })).not.toBeInTheDocument();
    expect(within(dialog).queryByText(/사진|앨범/)).not.toBeInTheDocument();
    expect(make()).toBeDisabled();
    await userEvent.type(field(), "  ");
    expect(make()).toBeDisabled();
    await userEvent.type(field(), "토익");
    expect(make()).toBeEnabled();
  });

  it("changes the cover once the typing has rested 0.3 seconds, and not before", async () => {
    const dialog = await open();
    const before = shown(dialog);
    expect(before).not.toBe(coverColumn("candle"));
    typeAt("화학 기초", (wait) => {
      wait(299);
      expect(shown(dialog)).toBe(before);
      wait(1);
      expect(shown(dialog)).toBe(coverColumn("candle"));
      // Unpainted, as nothing of the note is learned yet.
      expect(
        dialog.querySelector<HTMLElement>(".cover")?.style.getPropertyValue("--cover-line"),
      ).toBe(coverLine("candle", 0));
    });
  });

  it("goes back to the cover it opened on while the name is cleared, and follows the name written again", async () => {
    const dialog = await open();
    const before = shown(dialog);
    for (const [name, cover] of [
      ["화학 기초", coverColumn("candle")],
      ["", before],
      ["영어 단어", coverColumn("teapot")],
    ] as const) {
      typeAt(name, (wait) => {
        wait(300);
      });
      expect(shown(dialog)).toBe(cover);
    }
  });

  it("offers every cover in the same sheet, returns to the name on a press, and keeps the one chosen whatever the name says", async () => {
    const dialog = await open();
    await userEvent.type(field(), "화학 기초");
    await userEvent.click(screen.getByRole("button", { name: "표지 바꾸기" }));
    const choices = within(screen.getByRole("group", { name: "표지" }));
    expect(choices.getAllByRole("button")).toHaveLength(covers.length);
    // The cover the name says is ringed at once, the typing rested or not.
    expect(choices.getByRole("button", { pressed: true })).toHaveAccessibleName("양초");
    expect(screen.getAllByRole("dialog")).toHaveLength(1);
    await userEvent.click(choices.getByRole("button", { name: "달팽이" }));

    expect(field()).toHaveFocus();
    expect(field()).toHaveValue("화학 기초");
    // Cleared, then written again as another subject.
    for (const name of ["", "토익"]) {
      typeAt(name, (wait) => {
        wait(1000);
      });
      expect(shown(dialog)).toBe(coverColumn("snail"));
    }
  });

  it("leaves the covers for the name on their close, choosing none", async () => {
    await open();
    await userEvent.type(field(), "화학 기초");
    await userEvent.click(screen.getByRole("button", { name: "표지 바꾸기" }));
    await userEvent.click(screen.getByRole("button", { name: "닫기" }));
    expect(field()).toHaveValue("화학 기초");
    await userEvent.click(make());
    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    expect(db.rows.decks[0]).not.toHaveProperty("icon");
  });

  it("makes the note with the cover chosen and opens it", async () => {
    await open();
    await userEvent.type(field(), "화학 기초");
    await chooseCover("달팽이");
    await userEvent.click(make());
    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    expect(db.rows.decks).toEqual([
      expect.objectContaining({ name: "화학 기초", icon: "cover:snail" }),
    ]);
    expect(testRouter.push).toHaveBeenCalledWith(`/decks/${String(db.rows.decks[0]?.id)}`);
  });

  it("makes a note of no known subject with the cover it showed, and stores none", async () => {
    const dialog = await open();
    await userEvent.type(field(), "3단원");
    await waitFor(() => {
      expect(make()).toBeEnabled();
    });
    const before = shown(dialog);
    await userEvent.type(field(), "{Enter}");
    await waitFor(() => {
      expect(testRouter.push).toHaveBeenCalledOnce();
    });
    const [made] = db.rows.decks;
    expect(made).not.toHaveProperty("icon");
    expect(before).toBe(coverColumn(coverOf({ id: String(made?.id), name: "3단원" })));
  });
});
