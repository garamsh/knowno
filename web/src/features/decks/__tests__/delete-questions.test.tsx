import { act, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { uuidOf } from "@/testing/library";
import { testRouter } from "@/testing/router";

import { DeleteCard } from "../components/delete-card";
import { NoteSettings } from "../components/note-settings";
import type { DeckId } from "../library";

type Deletion = { deleted: true } | { deleted: false; message: string };
const remove = vi.fn<() => Promise<Deletion>>();
vi.mock("../actions", () => ({ deleteCard: () => remove(), deleteDeck: () => remove() }));

const close = vi.fn();
beforeEach(() => {
  remove.mockReset();
  close.mockReset();
  testRouter.push.mockClear();
});

const cases = [
  {
    what: "a card",
    ask: async () => {
      render(<DeleteCard id={uuidOf("card")} close={close} />);
      await userEvent.click(screen.getByRole("button", { name: "카드 삭제" }));
    },
    failure: "카드를 삭제하지 못했어요. 다시 시도해 주세요.",
    left: () => close.mock.calls.length,
  },
  {
    what: "a note",
    ask: async () => {
      render(
        <NoteSettings
          deck={{ id: uuidOf("deck") as DeckId, name: "French", publication: "private" }}
          cardCount={2}
          displayName={{ name: null }}
        />,
      );
      await userEvent.click(screen.getByRole("button", { name: "노트 설정" }));
      await userEvent.click(screen.getByRole("menuitem", { name: "노트 삭제" }));
    },
    failure: "노트를 삭제하지 못했어요. 다시 시도해 주세요.",
    left: () => testRouter.push.mock.calls.length,
  },
];

describe.each(cases)("deleting $what", ({ ask, failure, left }) => {
  it("cannot be cancelled once under way, and leaves when it is done", async () => {
    let answer: (result: Deletion) => void = () => undefined;
    remove.mockReturnValue(
      new Promise((resolve) => {
        answer = resolve;
      }),
    );
    await ask();
    const question = screen.getByRole("dialog");
    await userEvent.click(within(question).getByRole("button", { name: "삭제" }));

    await userEvent.click(within(question).getByRole("button", { name: "취소" }));
    await userEvent.keyboard("{Escape}");
    expect(question).toBeInTheDocument();
    expect(left()).toBe(0);

    await act(async () => {
      answer({ deleted: true });
      await Promise.resolve();
    });
    await waitFor(() => {
      expect(left()).toBe(1);
    });
  });

  it("says so over the question when the request itself fails, and can be tried again", async () => {
    remove.mockRejectedValueOnce(new TypeError("Failed to fetch"));
    remove.mockResolvedValueOnce({ deleted: true });
    await ask();
    const question = screen.getByRole("dialog");
    await userEvent.click(within(question).getByRole("button", { name: "삭제" }));
    expect(await within(question).findByRole("alert")).toHaveTextContent(failure);
    expect(left()).toBe(0);

    await userEvent.click(within(question).getByRole("button", { name: "삭제" }));
    await waitFor(() => {
      expect(left()).toBe(1);
    });
  });
});
