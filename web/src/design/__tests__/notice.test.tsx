import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";

import { Notice } from "../notice";

describe("the notice", () => {
  it("says what was done to a screen reader, and offers nothing where there is nothing to do", () => {
    render(<Notice said="노트를 공개했어요" />);
    expect(screen.getByRole("status")).toHaveTextContent("노트를 공개했어요");
    expect(screen.queryByRole("button")).toBeNull();
  });
  it("offers its one action, outside what is said", async () => {
    const press = vi.fn();
    render(<Notice said="칸을 삭제했어요" action={{ label: "되돌리기", press }} />);
    expect(screen.getByRole("status")).toHaveTextContent(/^칸을 삭제했어요$/u);
    await userEvent.click(screen.getByRole("button", { name: "되돌리기" }));
    expect(press).toHaveBeenCalledOnce();
  });
});
