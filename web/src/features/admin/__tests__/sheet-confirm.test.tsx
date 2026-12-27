import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, it, vi } from "vitest";

import { SheetConfirm } from "../components/sheet-confirm";

it("waits for a reason with the cancel ready, and says when the request itself fails", async () => {
  const action = vi.fn().mockRejectedValue(new TypeError("Failed to fetch"));
  render(
    <SheetConfirm
      label="이용 정지"
      question="정지할까요?"
      consequence="쓰지 못해요."
      confirmLabel="정지"
      reasonLabel="이유"
      look="text"
      action={action}
    />,
  );
  await userEvent.click(screen.getByRole("button", { name: "이용 정지" }));
  expect(screen.getByRole("button", { name: "정지" })).toBeDisabled();
  expect(screen.getByRole("button", { name: "취소" })).toBeEnabled();

  await userEvent.type(screen.getByRole("textbox", { name: "이유" }), "신고");
  await userEvent.click(screen.getByRole("button", { name: "정지" }));

  expect(await screen.findByText(/서버에 연결할 수 없어요/)).toBeInTheDocument();
  expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
  expect(action).toHaveBeenCalledExactlyOnceWith("신고");
});
