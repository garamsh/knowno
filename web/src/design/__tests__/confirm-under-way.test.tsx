import { act, fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, it, vi } from "vitest";

import { Confirm } from "../confirm";

// In a file of its own: a dialog an earlier test closed drops its history entry later, and that
// traversal would answer for the browser's back here.
it("stays open under every way to close it while its action is under way, and closes after", async () => {
  const close = vi.fn();
  const question = (pending: boolean) => (
    <Confirm
      title="버릴까요?"
      consequence="사라져요."
      confirmLabel="버리기"
      destructive
      pending={pending}
      onConfirm={vi.fn()}
      close={close}
    />
  );
  const { rerender } = render(question(true));
  const dialog = screen.getByRole("dialog");
  if (!(dialog instanceof HTMLDialogElement)) throw new Error("not a dialog");
  const user = userEvent.setup();
  const back = () =>
    new Promise<void>((resolve) => {
      window.addEventListener(
        "popstate",
        () => {
          resolve();
        },
        { once: true },
      );
      window.history.back();
    });

  for (const name of ["버리기", "취소", "닫기"])
    expect(screen.getByRole("button", { name })).toBeDisabled();
  await user.click(dialog);
  await user.keyboard("{Escape}");
  await act(back);
  // A browser closes the dialog itself on a second Escape.
  dialog.close();
  fireEvent(dialog, new Event("close"));
  expect(close).not.toHaveBeenCalled();
  expect(dialog).toHaveAttribute("open");

  // Control: the same ways close it once the action has ended.
  rerender(question(false));
  await user.click(dialog);
  expect(close).toHaveBeenCalledTimes(1);
  await user.keyboard("{Escape}");
  expect(close).toHaveBeenCalledTimes(2);
  await act(back);
  expect(close).toHaveBeenCalledTimes(3);
  await user.click(screen.getByRole("button", { name: "닫기" }));
  expect(close).toHaveBeenCalledTimes(4);
});
