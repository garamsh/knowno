"use client";

import Link from "next/link";
import { type ReactNode, useRef } from "react";

import { describeContent, holdsBlank, spokenCells, spokenContent } from "../card-content";
import { type Card, type Deck, publicationWord } from "../library";
import { CardEditor } from "./card-editor";
import { ListedSide } from "./listed-side";
import { SideBySide } from "./side-by-side";
import { EmptyDeck } from "./empty-deck";
import { ScreenSkeleton } from "@/design/screen-skeleton";
import { SearchField } from "@/design/search-field";
import { useAddressItem, useAddressValue } from "@/design/use-address";
import { NoMatches } from "./no-matches";
import { ListedCells } from "./whole-card";

/**
 * A note's page, as the final screens draw it (ADR 0150): [add], its "+ 카드 추가", and [settings], its ⋯, over its name, on a line of its own, two lines at most, in a `ScreenSkeleton`; while it holds a card, the "카드 검색" field, always shown;
 * [study]; then its cards, each in a box of its own, under that search, which keeps the cards whose 칸 hold it, revealed, ignoring case (ADR 0118,
 * ADR 0137), under a row pinned above the cards of "카드 n", "볼 카드" [due] while it is any, and the [mastered] count, or while none
 * is mastered the [learning] one, "m장 외우는 중", or, while searching, of the n found alone, with no
 * [study]; where it keeps none, `NoMatches` alone. Each row
 * shows the whole card (ADR 0370): a split card its front and its answer side by side with a line
 * between, and a whole card its 칸 as `ListedCells` draws them, what study hides until the reveal
 * marked. A click on a row opens the card in the editor, as on the phone (ADR 0143), with `?card=`
 * its id in the address; the search is `?q=`.
 */
export function CardGrid({
  deck,
  cards,
  mastered = 0,
  learning = 0,
  due = 0,
  study,
  add,
  settings,
}: {
  deck: Deck;
  cards: Card[];
  mastered?: number;
  learning?: number;
  due?: number;
  study?: ReactNode;
  add?: ReactNode;
  settings?: ReactNode;
}) {
  const word = publicationWord(deck.publication);
  const reach =
    mastered === 0 && learning > 0
      ? `${String(learning)}장 외우는 중`
      : `${String(mastered)}장 익힘`;
  const [search, setSearch, writeSearch] = useAddressValue("q");
  const field = useRef<HTMLInputElement>(null);
  const [editing, edit, closeEditor] = useAddressItem("card", cards);
  const rows = cards.map((card) => {
    const whole = holdsBlank(card.cells);
    return {
      id: card.id,
      card,
      blocks: card.front,
      backBlocks: card.back,
      cells: card.cells,
      front: whole ? spokenCells(card.cells, false) : spokenContent(card.front, false),
      whole,
      faces: [card.front, card.back].map(describeContent),
      back: whole ? spokenCells(card.cells, true) : describeContent(card.back),
    };
  });
  const needle = search.trim().toLocaleLowerCase();
  const shown = needle
    ? rows.filter((row) => row.faces.some((face) => face.toLocaleLowerCase().includes(needle)))
    : rows;

  const actions = (
    <>
      {add}
      {settings}
    </>
  );
  const frame = (search: ReactNode, body: ReactNode) => (
    <ScreenSkeleton title={deck.name} userTitle actions={actions} search={search}>
      {body}
    </ScreenSkeleton>
  );
  if (cards.length === 0) return frame(null, <EmptyDeck />);
  return frame(
    <SearchField
      ref={field}
      label="카드 검색"
      value={search}
      onChange={(event) => {
        setSearch(event.target.value);
      }}
      onBlur={writeSearch}
    />,
    <>
      {shown.length === 0 ? (
        <NoMatches
          things="카드"
          search={search}
          field={field}
          clear={() => {
            setSearch("");
          }}
        />
      ) : (
        <>
          {!needle && study}
          <section aria-label="카드" className="flex flex-col gap-3">
            <div className="sticky top-(--photo-import-bar,0px) z-[1] flex min-h-tap-target flex-wrap items-center justify-between gap-x-3 bg-ground">
              <span className="flex items-baseline gap-2 px-1">
                <h2 className="text-label">카드 {shown.length}</h2>
                {!needle && (
                  <span className="text-secondary text-muted">
                    {[
                      ...(due > 0 ? [`볼 카드 ${String(due)}`] : []),
                      reach,
                      ...(word ? [word] : []),
                    ].join(" · ")}
                  </span>
                )}
              </span>
            </div>
            <ul className="@container flex flex-col gap-2">
              {shown.map((row) => (
                <li key={row.id} className="flex overflow-hidden rounded-field bg-surface">
                  <Link
                    // Followed only into a new tab; a click opens the card over this page.
                    href={`?card=${encodeURIComponent(row.id)}`}
                    prefetch={false}
                    aria-haspopup="dialog"
                    aria-label={`${row.front}, 뒷면 ${row.back}`}
                    onClick={(event) => {
                      if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
                      event.preventDefault();
                      edit(row.card);
                    }}
                    className="pressable flex min-h-card-row w-full items-center px-4 py-3 text-left break-words focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ink"
                  >
                    {row.whole ? (
                      <ListedCells cells={row.cells} />
                    ) : row.backBlocks.length > 0 ? (
                      <SideBySide
                        front={<ListedSide blocks={row.blocks} />}
                        back={<ListedSide blocks={row.backBlocks} />}
                      />
                    ) : (
                      <span className="block min-w-0 text-body-strong">
                        <ListedSide blocks={row.blocks} />
                      </span>
                    )}
                  </Link>
                </li>
              ))}
            </ul>
          </section>
        </>
      )}
      {editing && <CardEditor key={editing.id} deck={deck} card={editing} close={closeEditor} />}
    </>,
  );
}
