import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

import { SidePanel } from "../side-panel";

vi.mock("next/navigation", () => ({ useRouter: () => ({ push: () => undefined }) }));

function Page({ open }: { open: boolean }) {
  return (
    <div>
      <main>
        <button type="button">연 곳</button>
      </main>
      {open && (
        <SidePanel label="자세히" close="/users">
          <p>내용</p>
        </SidePanel>
      )}
    </div>
  );
}

describe("a side panel lying over its page", () => {
  it("holds the page inert and takes focus, and gives both back when closed", () => {
    const { rerender } = render(<Page open={false} />);
    const opener = screen.getByRole("button", { name: "연 곳" });
    opener.focus();

    rerender(<Page open />);
    expect(screen.getByRole("main", { hidden: true })).toHaveAttribute("inert");
    expect(screen.getByRole("complementary", { name: "자세히" })).toHaveFocus();

    rerender(<Page open={false} />);
    expect(screen.getByRole("main")).not.toHaveAttribute("inert");
    expect(opener).toHaveFocus();
  });
});
