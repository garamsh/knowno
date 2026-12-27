import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { expect, it, vi } from "vitest";

import { EmptyState } from "../empty-state";

const mascot = () => document.querySelector('img[src*="knowno-thinking"]');

it("draws the first of a list with the mascot over its sentence and its one action as the primary", async () => {
  const press = vi.fn();
  render(<EmptyState first title="아직 없어요" action={{ label: "만들기", press }} />);

  const region = screen.getByRole("region", { name: "아직 없어요" });
  expect(region).toContainElement(screen.getByRole("heading", { level: 2, name: "아직 없어요" }));
  expect(mascot()).not.toBeNull();
  expect(screen.queryByRole("status")).not.toBeInTheDocument();
  const [button, ...others] = screen.getAllByRole("button");
  if (!button) throw new Error("it offers its action");
  expect(others).toEqual([]);
  expect(button).toHaveClass("bg-primary");
  await userEvent.click(button);
  expect(press).toHaveBeenCalledOnce();
});

it("draws a search with nothing found as a status over a secondary button, with no mascot", () => {
  render(
    <EmptyState
      title="‘가’ 노트가 없어요"
      line="다른 낱말로 찾아 보세요"
      action={{ label: "검색 지우기", press: vi.fn() }}
    />,
  );

  expect(screen.getByRole("status")).toHaveTextContent("‘가’ 노트가 없어요다른 낱말로 찾아 보세요");
  expect(mascot()).toBeNull();
  expect(screen.getByRole("button", { name: "검색 지우기" })).toHaveClass("bg-surface");
});

it("draws an action that goes elsewhere as a link", () => {
  render(
    <EmptyState title="없어요" action={{ label: "닫기", href: "/decks", onClick: vi.fn() }} />,
  );

  expect(screen.getByRole("link", { name: "닫기" })).toHaveAttribute("href", "/decks");
  expect(screen.queryByRole("button")).not.toBeInTheDocument();
});
