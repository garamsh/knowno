import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";

import { uuidOf } from "@/testing/library";

import { DeckList, type DeckRow } from "../components/deck-list";
import { coverColumn, coverLine } from "../cover";
import { parseDeckId } from "../library";

/** A row of the note [name], whose cards the rest of [row] counts. */
function rowOf(name: string, row: Partial<DeckRow> = {}): DeckRow {
  const id = parseDeckId(uuidOf(name));
  if (!id) throw new Error("the fixed id is a uuid");
  return { deck: { id, name, publication: "private" }, cards: 0, today: 0, ...row };
}

/** The row of the note [name] drawn. */
const drawn = (name: string) => screen.getByRole("link", { name: new RegExp(`^${name}, `) });
/** The cover the row of the note [name] draws. */
function cover(name: string): HTMLElement {
  const found = drawn(name).querySelector<HTMLElement>(".cover");
  if (!found) throw new Error("a row draws its cover");
  return found;
}

describe("the 노트 page's list", () => {
  it("says there is no note yet over the button that opens 새 노트, and nothing of it with a note", async () => {
    const { rerender } = render(<DeckList rows={[]} />);
    expect(screen.getByRole("heading", { name: "첫 노트를 만들어 볼까요?" })).toBeInTheDocument();
    expect(screen.queryByRole("searchbox")).toBeNull();
    await userEvent.click(screen.getByRole("button", { name: "새 노트 만들기" }));
    expect(screen.getByRole("dialog", { name: "새 노트" })).toBeInTheDocument();
    rerender(<DeckList rows={[rowOf("French")]} />);
    expect(screen.queryByText("첫 노트를 만들어 볼까요?")).toBeNull();
    expect(screen.queryByRole("button", { name: "새 노트 만들기" })).toBeNull();
  });
});

describe("a deck's row", () => {
  it.each([
    ["mastered", { mastered: 12, learning: 15 }, "60장 중 12장 익힘"],
    ["learned while none is mastered", { mastered: 0, learning: 15 }, "60장 중 15장 외우는 중"],
    ["mastered, as none, of a deck not studied", { mastered: 0, learning: 0 }, "60장 중 0장 익힘"],
    ["of a deck whose day cannot be read", {}, "60장"],
  ])("says under the name how many of its cards are %s", (_, counts, line) => {
    render(<DeckList rows={[rowOf("French", { cards: 60, ...counts })]} />);
    expect(drawn("French")).toHaveAccessibleName(`French, ${line}`);
    const [, second] = drawn("French").querySelectorAll("span > span.text-caption, b");
    expect(drawn("French")).toHaveTextContent(line);
    // Its count alone is in bold ink.
    if ("mastered" in counts) expect(second).toHaveClass("font-bold", "text-ink");
  });

  it("says 0장 alone of a deck with no card", () => {
    render(<DeckList rows={[rowOf("Empty", { mastered: 0, learning: 0, painted: 0 })]} />);
    expect(drawn("Empty")).toHaveAccessibleName("Empty, 0장");
  });

  it("says 볼 카드 n with the number alone in the accent and no chip, and nothing for none", () => {
    render(<DeckList rows={[rowOf("French", { cards: 4, today: 2 }), rowOf("Later")]} />);
    const count = within(drawn("French")).getByText("2");
    expect(count).toHaveClass("text-accent", "text-body-strong");
    expect(count.parentElement).toHaveTextContent("볼 카드 2");
    expect(count.parentElement).toHaveClass("text-muted");
    expect(count.parentElement?.className).not.toMatch(/bg-/);
    expect(drawn("French")).toHaveAccessibleName("French, 볼 카드 2, 4장");
    expect(drawn("Later")).not.toHaveTextContent("볼 카드");
  });

  it("draws the cover its name says, or its stored one, painted as far as its cards are learned", () => {
    const stored = rowOf("Later", { painted: 1 });
    render(
      <DeckList
        rows={[
          rowOf("화학 기초", { cards: 4, painted: 0.4 }),
          { ...stored, deck: { ...stored.deck, icon: "cover:snail" } },
        ]}
      />,
    );
    const chemistry = cover("화학 기초").style;
    expect(chemistry.getPropertyValue("--cover-column")).toBe(coverColumn("candle"));
    expect(chemistry.getPropertyValue("--cover-line")).toBe(coverLine("candle", 0.4));
    expect(cover("Later").style.getPropertyValue("--cover-column")).toBe(coverColumn("snail"));
  });

  it("draws a photo of before the covers over the cover, against a note with none", () => {
    const row = rowOf("French");
    render(
      <DeckList
        rows={[{ ...row, deck: { ...row.deck, imageUrl: "https://signed/photo" } }, rowOf("Later")]}
      />,
    );
    const photo = (name: string) => drawn(name).querySelector("[style*='background-image']");
    expect(photo("French")).toHaveStyle({ backgroundImage: 'url("https://signed/photo")' });
    expect(photo("French")).toHaveClass("absolute", "inset-0", "bg-cover");
    expect(cover("French")).toBeInTheDocument();
    expect(photo("Later")).toBeNull();
  });
});

describe("the paint of the note opened last", () => {
  const rows = (painted: number) => [
    rowOf("French", { cards: 4, painted }),
    rowOf("Later", { cards: 4, painted }),
  ];
  const spreads = (name: string) => cover(name).querySelector(".cover-spread") !== null;

  it("spreads from what it was once, when its cards have come further, and no other's", async () => {
    const list = render(<DeckList rows={rows(0.2)} />);
    expect([spreads("French"), spreads("Later")]).toEqual([false, false]);
    await userEvent.click(drawn("French"));
    list.unmount();

    const back = render(<DeckList rows={rows(0.5)} />);
    expect([spreads("French"), spreads("Later")]).toEqual([true, false]);
    expect(cover("French").style.getPropertyValue("--cover-from")).toBe(
      coverLine("word-cards", 0.2),
    );
    // A row a search takes away and brings back is not spread again.
    await userEvent.type(screen.getByRole("searchbox"), "Later");
    await userEvent.clear(screen.getByRole("searchbox"));
    expect(spreads("French")).toBe(false);
    back.unmount();

    // Nor on the next visit.
    render(<DeckList rows={rows(0.5)} />);
    expect(spreads("French")).toBe(false);
  });
});

describe("what stands over the notes", () => {
  it("is drawn over the list, and not where there is no note", () => {
    const lead = <button type="button">lead</button>;
    const { rerender } = render(<DeckList rows={[]} lead={lead} />);
    expect(screen.queryByRole("button", { name: "lead" })).toBeNull();
    rerender(<DeckList rows={[rowOf("French")]} lead={lead} />);
    expect(screen.getByRole("button", { name: "lead" })).toBeInTheDocument();
  });
});
