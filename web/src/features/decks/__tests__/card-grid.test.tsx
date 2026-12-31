import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import { blanksUnder, markedBlanksUnder } from "@/testing/whole-cards";

import { type Cell, sidesOf } from "../card-content";
import { CardGrid } from "../components/card-grid";
import type { Card, CardId, Deck, DeckId } from "../library";
import { textCell } from "../card-content";
import { clozeContent } from "@/testing/content";

const deck: Deck = { id: "d" as DeckId, name: "한국사", publication: "private" as const };

/** A card of [cells], its sides as they read. */
function card(id: string, cells: Cell[]): Card {
  return { id: id as CardId, deckId: deck.id, createdAt: 0, cells, ...sidesOf(cells) };
}

/** The note's card list holding [cells] as its one card, and that card's row. */
function row(cells: Cell[]): HTMLElement {
  render(<CardGrid deck={deck} cards={[card("c", cells)]} />);
  // A row's name carries its whole card, so the one row is found by what every row's name holds.
  return within(screen.getByRole("region", { name: "카드" })).getByRole("link", {
    name: /, 뒷면 /,
  });
}

/** The plain boxes of added parts under [element], each its text. */
const boxed = (element: HTMLElement) =>
  [...element.querySelectorAll("[data-hidden-box]")].map((box) => {
    expect(box).toHaveClass("bg-hidden", "text-body", "text-ink");
    return box.textContent;
  });

describe("a note's card list row (#629)", () => {
  it("has no 뒷면 보기 switch: every card is shown whole when the page opens", () => {
    render(
      <CardGrid deck={deck} cards={[card("a", [textCell("조선의 최고 법전은?", "경국대전")])]} />,
    );
    expect(screen.queryByRole("switch")).not.toBeInTheDocument();
    expect(screen.queryByText("뒷면 보기")).not.toBeInTheDocument();
    expect(screen.getByRole("link", { name: "조선의 최고 법전은?, 뒷면 경국대전" })).toBeVisible();
  });

  it("shows a 글's front and its back side by side, the back unmarked", () => {
    const shown = row([textCell("조선의 최고 법전은?", "경국대전")]);
    expect(boxed(shown)).toEqual([]);
    expect(shown.querySelector('[class*="grid-cols-[42%_1fr]"]')).not.toBeNull();
    expect(shown).toHaveTextContent(/^조선의 최고 법전은\?경국대전$/);
  });

  it("shows a 단어's word and its meanings beside it, unmarked", () => {
    const shown = row([
      {
        kind: "word",
        term: "ephemeral",
        senses: [{ labels: [], meaning: "덧없는", examples: [] }],
        ask: "term",
      },
    ]);
    expect(boxed(shown)).toEqual([]);
    expect(shown).toHaveTextContent(/^ephemeral덧없는$/);
  });

  it("shows a 빈칸's sentence with each blank filled and marked, none empty", () => {
    const shown = row([
      {
        kind: "blank",
        block: clozeContent("세종대왕은 {{c1::1443}}년에 {{c2::훈민정음}}을 창제했다."),
      },
    ]);
    expect(markedBlanksUnder(shown)).toEqual(["1443", "훈민정음"]);
    expect(blanksUnder(shown)).toEqual({ "1443": false, 훈민정음: false });
    for (const blank of shown.querySelectorAll("[data-blank]")) {
      expect(blank).toHaveClass("bg-hidden", "font-bold");
      expect(blank).not.toHaveClass("text-transparent");
    }
  });

  it("shows a 표's first three rows, its hidden cells marked, and how many rows it leaves", () => {
    const rows = [
      ["태종", "호패법"],
      ["세종", "훈민정음"],
      ["세조", "직전법"],
      ["성종", "경국대전"],
      ["연산군", "무오사화"],
    ];
    const shown = row([
      {
        kind: "blank",
        block: {
          kind: "table",
          columns: ["왕", "업적"],
          rows,
          blanks: rows.map((_, at) => ({ row: at, column: 1 })),
          spans: [],
        },
      },
    ]);
    expect(markedBlanksUnder(shown)).toEqual(["호패법", "훈민정음", "직전법"]);
    expect(within(shown).getByText("외 2행")).toBeInTheDocument();
    expect(shown).not.toHaveTextContent("성종");
    // Control: a shown cell is drawn.
    expect(shown).toHaveTextContent("태종");
    // The head alone is bold.
    expect(within(shown).getByText("왕")).toHaveClass("font-bold");
    expect(within(shown).getByText("태종").parentElement).not.toHaveClass("font-bold");
    for (const blank of shown.querySelectorAll("[data-blank]")) {
      expect(blank).not.toHaveClass("font-bold");
    }
    // The first column has no left padding, so it starts where "외 2행" does.
    for (const first of ["왕", "태종"]) {
      const cell = within(shown).getByText(first).closest("[data-table] > span");
      expect(cell).not.toHaveClass("pl-2");
    }
    expect(within(shown).getByText("업적")).toHaveClass("pl-2");
  });

  it("fills a 사진's boxes over its photo, its answers beside it", () => {
    const shown = row([
      {
        kind: "blank",
        block: {
          kind: "image",
          media: "m",
          width: 4,
          height: 3,
          boxes: [
            { id: "a", x: 0.1, y: 0.1, w: 0.3, h: 0.2, answer: "한양" },
            { id: "b", x: 0.5, y: 0.6, w: 0.3, h: 0.2, answer: "개성" },
          ],
        },
      },
    ]);
    const boxes = [...shown.querySelectorAll("[data-box]")];
    expect(boxes.map((box) => box.getAttribute("data-box"))).toEqual(["marked", "marked"]);
    for (const box of boxes) {
      expect(box).toHaveClass("bg-hidden-box");
      expect(box).toBeEmptyDOMElement();
    }
    expect(within(shown).getByText("한양, 개성")).toBeInTheDocument();
    expect(boxed(shown)).toEqual([]);
    // At the start of its line, no wider than the thumbnail height at its aspect ratio; e2e/card-list.spec.ts measures it.
    const frame = shown.querySelector<HTMLElement>("[data-image]");
    expect(frame?.style.maxWidth).toBe("calc(var(--spacing-listed-photo) * 4 / 3)");
    expect(frame).not.toHaveClass("mx-auto");
    expect(frame).toHaveClass("rounded-lg");
  });

  it("cuts a long card at eight lines a side, wrapping between words", () => {
    const long = Array.from({ length: 200 }, () => "낱말").join(" ");
    const split = row([textCell(`앞 ${long}`, `뒤 ${long}`)]);
    for (const text of [`앞 ${long}`, `뒤 ${long}`]) {
      expect(within(split).getByText(text).closest(".line-clamp-8")).toHaveClass("break-keep");
    }
  });

  it("cuts a whole card's shown part and its added part at eight lines", () => {
    const long = Array.from({ length: 200 }, () => "낱말").join(" ");
    const whole = row([
      { kind: "blank", block: clozeContent(`{{c1::답}} ${long}`) },
      textCell(`앞 ${long}`, `뒤 ${long}`),
    ]);
    for (const text of [`앞 ${long}`, `뒤 ${long}`]) {
      expect(within(whole).getByText(text).closest(".line-clamp-8")).toHaveClass("break-keep");
    }
    expect(whole.querySelector("[data-blank]")?.closest(".line-clamp-8")).not.toBeNull();
  });

  it("draws a whole card's added part in a plain box, the whole row at body size", () => {
    const whole = row([
      textCell("앞", "뒤"),
      { kind: "blank", block: clozeContent("{{c1::답}} 문장") },
    ]);
    expect(boxed(whole).length).toBeGreaterThan(0);
    expect(whole.querySelector("[role=group]")).toHaveClass("text-body", "text-left");
  });
});
