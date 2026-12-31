import type { ReactNode } from "react";

import {
  audioLength,
  type Cell,
  type CellPart,
  type Content,
  cellRuns,
  describeContent,
  shownParts,
  spokenContent,
} from "../card-content";
import { documentText } from "@/design/markup-engine";
import { type ClozeSpan, MarkupRuns, MarkupText } from "@/design/markup-text";
import { ListedCloze } from "./listed-cloze";
import { PhotoFrame } from "./photo-frame";
import { SideBySide } from "./side-by-side";
import { SensesText } from "./side-text";

/**
 * A whole card's front, its blocks in order: a text block as its title, a cloze as its sentence,
 * a table as its table and a photo as its frame with its boxes, with each blank empty, or filled
 * in place when [revealed] (ADR 0068, ADR 0109), a table's span inside its cell's text
 * (ADR 0110), and a sound as "소리" and its length, which the study page's controls play
 * (ADR 0112). An empty blank keeps its answer's width, so filling it moves nothing. It reads as
 * `spokenContent` says, blanks as "빈칸" until revealed. It is spans throughout, so a button can
 * hold it. Centred, its text block in the headline, as a card draws it; [inRow], from the start,
 * in a list row's style in bold (ADR 0119).
 */
export function WholeCard({
  blocks,
  revealed,
  inRow = false,
}: {
  blocks: Content[];
  revealed: boolean;
  inRow?: boolean;
}) {
  const parts = blocks.map((block) => ({ block, added: false }));
  return <WholeParts parts={parts} revealed={revealed} inRow={inRow} />;
}

/**
 * A card of [cells] drawn whole, each 칸 in place (ADR 0137): before the reveal a 글's front as
 * its title, a 단어's asked side, each blank empty and a front photo or sound, a 칸 with nothing
 * before it drawing nothing; [revealed], every 칸 revealed, a blank filled, an added part under
 * its first part at the back's size and colour, and a back photo or sound in its place.
 * [studied], as study's cards draw it (#635): each empty blank, a table's hidden cell included, a
 * plain box [blankEms] wide at its line's height whatever its answer, a filled one its answer
 * marked, and each photo's box filled, its answer on it once revealed (ADR 0370).
 */
export function WholeCells({
  cells,
  revealed,
  inRow = false,
  studied = false,
}: {
  cells: Cell[];
  revealed: boolean;
  inRow?: boolean;
  studied?: boolean;
}) {
  return (
    <WholeParts
      parts={shownParts(cells, revealed)}
      revealed={revealed}
      inRow={inRow}
      look={studied ? "studied" : "card"}
    />
  );
}

/**
 * A card of [cells] as a note's card list draws it (ADR 0370): every 칸 revealed, and what study
 * hides until the reveal marked: each blank in bold on the mark, each photo's box filled, and each
 * added part in a [HiddenBox]. A part is cut at eight lines, a cloze's near its first blank
 * ([ListedCloze]), and a table shows its first [listedRows] rows and how many it leaves.
 */
export function ListedCells({ cells }: { cells: Cell[] }) {
  return <WholeParts parts={shownParts(cells, true)} revealed inRow look="listed" />;
}

/**
 * How a whole card is drawn: as the card editor draws a card, as study's cards (#635), or as a
 * card list's row (#629).
 */
type Look = "card" | "studied" | "listed";

/** How wide an empty blank's box is on study's cards, in ems of its text (#635). */
export const blankEms = 2;

/**
 * How long a front of [blocks] reads, in characters: its text, each blank counted as [blankEms],
 * its box's width, as the phone's `faceLength` (#635).
 */
export function faceLength(blocks: Content[]): number {
  return blocks.reduce((sum, block) => {
    switch (block.kind) {
      case "text":
        return sum + block.markup.plain.length;
      case "senses":
        return sum + describeContent([block]).length;
      case "cloze":
        return sum + documentText(block.markup.document, () => "x".repeat(blankEms)).length;
      case "table":
        return (
          sum +
          block.columns.join("").length +
          block.rows
            .flatMap((cells, row) => cells.flatMap((_, column) => cellRuns(block, row, column)))
            .reduce((length, run) => length + (run.blank ? blankEms : run.text.length), 0)
        );
      case "image":
      case "audio":
      case "unsupported":
        return sum;
    }
  }, 0);
}

/** The rows of a table a card list's row shows. */
const listedRows = 3;

/** A table cell's left padding: a card list's first column starts where the row's text does. */
function cellStart(listed: boolean, column: number): string {
  return listed && column === 0 ? "" : "pl-2";
}

/** [children] in a plain box, cut at eight lines, as a card list marks a revealed part. */
export function HiddenBox({ children }: { children: ReactNode }) {
  return (
    <span data-hidden-box className="block rounded-chip bg-hidden px-3 py-2 text-body text-ink">
      <span className="line-clamp-8 break-keep">{children}</span>
    </span>
  );
}

function WholeParts({
  parts,
  revealed,
  inRow,
  look = "card",
}: {
  parts: CellPart[];
  revealed: boolean;
  inRow: boolean;
  look?: Look;
}) {
  const listed = look === "listed";
  const addedStyle = listed
    ? "text-body text-ink"
    : inRow
      ? "font-normal text-ink-2"
      : "text-whole-added text-ink-2";
  /** A part of a card list's row: an added one in a plain box, each cut at eight lines. */
  const listedPart = (index: number, added: boolean, children: ReactNode) =>
    added ? (
      <span key={index} aria-hidden className={addedStyle}>
        <HiddenBox>{children}</HiddenBox>
      </span>
    ) : (
      <span key={index} aria-hidden className="line-clamp-8 break-keep">
        {children}
      </span>
    );
  return (
    <span
      role="group"
      aria-label={spokenContent(
        parts.map(({ block }) => block),
        revealed,
      )}
      className={`flex w-full flex-col ${listed ? "gap-2" : "gap-3"} break-words whitespace-pre-wrap ${listed ? "text-left text-body" : inRow ? "text-left text-body-strong" : ""}`}
    >
      {parts.map(({ block, added }, index) => {
        if (listed && block.kind === "text") {
          return listedPart(index, added, <MarkupText document={block.markup.document} />);
        }
        if (listed && block.kind === "senses") {
          return listedPart(index, added, <SensesText senses={block.senses} />);
        }
        if (listed && block.kind === "image") {
          const answers = block.boxes
            .map((box) => box.answer?.trim() ?? "")
            .filter((answer) => answer !== "");
          const photo = <PhotoFrame image={block} revealed marked />;
          return (
            <span key={index} aria-hidden className="block">
              {answers.length > 0 ? (
                <SideBySide
                  front={photo}
                  back={<span className="line-clamp-8 break-keep">{answers.join(", ")}</span>}
                />
              ) : (
                photo
              )}
            </span>
          );
        }
        switch (block.kind) {
          case "text":
            return (
              <span
                key={index}
                aria-hidden
                className={added ? addedStyle : inRow ? "" : "text-whole-front"}
              >
                <MarkupText document={block.markup.document} />
              </span>
            );
          case "cloze": {
            const blank = (span: ClozeSpan) => (
              <Blank
                answer={<MarkupRuns content={span.answer} />}
                hint={span.hint}
                revealed={revealed}
                look={look}
              />
            );
            if (listed) {
              // Keyed by its text, so an edited one is fitted again from its start.
              const key = `${String(index)} ${documentText(block.markup.document)}`;
              return <ListedCloze key={key} document={block.markup.document} cloze={blank} />;
            }
            return (
              <span key={index} aria-hidden>
                <MarkupText
                  document={block.markup.document}
                  joined={look === "studied" && !revealed}
                  cloze={blank}
                />
              </span>
            );
          }
          case "table": {
            // A card list's row shows a table's first rows and how many it leaves.
            const rows = listed ? block.rows.slice(0, listedRows) : block.rows;
            const left = block.rows.length - rows.length;
            const grid = (
              <span
                key={index}
                aria-hidden
                data-table
                className={`grid text-body max-[15rem]:wrap-anywhere ${listed ? "" : "border-t border-l border-outline"}`}
                style={{ gridTemplateColumns: `repeat(${String(block.columns.length)}, auto)` }}
              >
                {block.columns.map((cell, column) => (
                  <span
                    key={`h-${String(column)}`}
                    className={`py-1 pr-2 font-bold ${cellStart(listed, column)} ${listed ? "" : "border-r border-b border-outline bg-ground"}`}
                  >
                    {cell}
                  </span>
                ))}
                {rows.flatMap((cells, row) =>
                  cells.map((_, column) => (
                    <span
                      key={`${String(row)}-${String(column)}`}
                      className={`py-1 pr-2 ${cellStart(listed, column)} ${listed ? "border-t border-hairline" : "border-r border-b border-outline"} ${column === 0 && !listed ? "font-bold" : ""}`}
                    >
                      {cellRuns(block, row, column).map((run, at) =>
                        run.blank ? (
                          <Blank
                            key={at}
                            answer={run.text}
                            revealed={revealed}
                            look={look}
                            strong={false}
                          />
                        ) : (
                          <span key={at}>{run.text}</span>
                        ),
                      )}
                    </span>
                  )),
                )}
              </span>
            );
            if (left === 0) return grid;
            return (
              <span key={index} className="flex flex-col gap-1">
                {grid}
                <span aria-hidden className="text-caption font-normal text-ink-2">
                  외 {left}행
                </span>
              </span>
            );
          }
          case "senses":
            return (
              <span key={index} aria-hidden className={added ? addedStyle : ""}>
                <SensesText senses={block.senses} />
              </span>
            );
          case "image":
            return (
              <PhotoFrame
                key={index}
                image={block}
                revealed={revealed}
                studied={look === "studied"}
              />
            );
          case "audio":
            return (
              <span
                key={index}
                aria-hidden
                data-audio={block.media}
                className="text-body text-muted"
              >
                소리 {audioLength(block.durationMs)}
              </span>
            );
          case "unsupported":
            return (
              <span key={index} aria-hidden className="text-body text-muted italic">
                [이 버전에서 표시할 수 없는 내용: {block.type}]
              </span>
            );
        }
      })}
    </span>
  );
}

/**
 * A blank: an empty gap of its answer's width over a muted underline, its answer not drawn, so
 * hidden content shows as nothing (ADR 0119), a [hint] drawn in it; or its answer filled on the
 * brand tint. In a card list's row it is filled on the mark, in bold where [strong]. On study's cards it is a
 * plain box [blankEms] wide at its line's height, its answer not in it but its hint, or its answer
 * filled on the mark (ADR 0370).
 */
function Blank({
  answer,
  hint = null,
  revealed,
  look,
  strong = true,
}: {
  answer: ReactNode;
  hint?: string | null;
  revealed: boolean;
  look: Look;
  strong?: boolean;
}) {
  if (look === "studied" && !revealed) {
    return (
      <span
        data-blank="boxed"
        className="inline-block min-h-[calc(1lh-var(--spacing))] max-w-full rounded-lg bg-hidden-box px-1 align-middle text-secondary text-ink"
        style={
          hint === null ? { width: `${String(blankEms)}em` } : { minWidth: `${String(blankEms)}em` }
        }
      >
        {hint}
      </span>
    );
  }
  return (
    <span
      data-blank={look === "card" ? (revealed ? "filled" : "empty") : "marked"}
      className={`rounded-sm px-1 ${look === "card" ? (revealed ? "bg-brand-tint" : "text-transparent underline decoration-muted") : look === "listed" && strong ? "bg-hidden font-bold" : "bg-hidden"}`}
    >
      {!revealed && look === "card" && hint !== null ? (
        <span className="text-muted">{hint}</span>
      ) : (
        answer
      )}
    </span>
  );
}
