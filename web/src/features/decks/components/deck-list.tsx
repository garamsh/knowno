"use client";

import Link from "next/link";
import { type ReactNode, useEffect, useRef, useState } from "react";

import { Chip } from "@/design/chip";
import { ScreenSkeleton } from "@/design/screen-skeleton";
import { SearchField } from "@/design/search-field";
import { useAddressValue } from "@/design/use-address";

import { type Deck, publicationWord } from "../library";
import { EmptyNotes } from "./empty-notes";
import { NoMatches } from "./no-matches";
import { NoteCover } from "./note-cover";

/**
 * A deck as its row shows it: its card count, how many it has left to review today, and how
 * many of its cards are mastered (익힘) and being learned (외우는 중) and how much of its cover they
 * paint, unknown while the day cannot be read.
 */
export type DeckRow = {
  deck: Deck;
  cards: number;
  today: number;
  mastered?: number;
  learning?: number;
  painted?: number;
};

/** The note opened last from the list, the one a study that has just ended was of, and how much of its cover was painted. */
let opened: { id: string; painted: number } | null = null;

/**
 * The 노트 page, as the phone's 노트 tab draws it (ADR 0165): "노트" with [actions], the "노트 검색"
 * field under it, keeping the decks whose name holds it, ignoring case, while there is any deck; then [notice] and, while there is any deck, [lead],
 * and a row per deck that opens it: its cover, painted as far as its cards are learned (ADR 0325),
 * its name with "공개" when it is published and "볼 카드 n" while it has cards to review today
 * (ADR 0096), and under it "n장 중 m장 익힘", or while none is mastered and some are studied "n장 중
 * m장 외우는 중", or "0장" for a deck with no card. When the note opened last has come further since,
 * its cover's paint spreads from what it was. With no deck it is `EmptyNotes`, and with none the search keeps, `NoMatches`.
 */
export function DeckList({
  rows,
  lead,
  notice,
  actions,
}: {
  rows: DeckRow[];
  /** What stands over the notes while there is any. */
  lead?: ReactNode;
  notice?: ReactNode;
  actions?: ReactNode;
}) {
  const [search, setSearch, writeSearch] = useAddressValue("q");
  const field = useRef<HTMLInputElement>(null);
  const [left, setLeft] = useState(opened);
  useEffect(() => {
    opened = null;
  }, []);
  const needle = search.trim().toLocaleLowerCase();
  const shown = needle
    ? rows.filter((row) => row.deck.name.toLocaleLowerCase().includes(needle))
    : rows;
  const list = (
    <section aria-label="노트 목록" className="flex flex-1 flex-col gap-3">
      {notice}
      {rows.length > 0 && lead}
      {rows.length === 0 ? (
        <EmptyNotes />
      ) : shown.length === 0 ? (
        <NoMatches
          things="노트"
          search={search}
          field={field}
          clear={() => {
            setSearch("");
          }}
        />
      ) : (
        <ul className="grid grid-cols-1 gap-row-gap lg:grid-cols-2">
          {shown.map((row) => {
            const { deck, cards, today, mastered = 0, learning = 0, painted = 0 } = row;
            const progress = progressOf(
              cards,
              row.mastered === undefined ? null : mastered,
              learning,
            );
            const word = publicationWord(deck.publication);
            return (
              <li key={deck.id}>
                <Link
                  href={`/decks/${encodeURIComponent(deck.id)}`}
                  aria-label={`${deck.name}, ${word ? `${word}, ` : ""}${today > 0 ? `볼 카드 ${String(today)}, ` : ""}${progress.of}${progress.count}${progress.word}`}
                  onClick={() => {
                    opened = { id: deck.id, painted };
                  }}
                  className="pressable flex min-h-13 items-center gap-3 rounded-row bg-surface py-3 pr-4 pl-3 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
                >
                  <NoteCover
                    deck={deck}
                    painted={painted}
                    from={left?.id === deck.id ? left.painted : undefined}
                  />
                  <span className="flex min-w-0 flex-1 flex-col gap-1">
                    {/* What stands beside the name goes under it where the two do not fit on one line. */}
                    <span className="flex flex-wrap items-center justify-between gap-x-2">
                      <span className="max-w-full text-body-strong break-words">{deck.name}</span>
                      <span className="flex flex-wrap items-center gap-x-2 empty:hidden">
                        {word && <Chip>{word}</Chip>}
                        {today > 0 && (
                          <span className="shrink-0 text-caption text-muted">
                            볼 카드 <b className="text-body-strong text-accent">{today}</b>
                          </span>
                        )}
                      </span>
                    </span>
                    <span className="text-caption text-muted">
                      {progress.of}
                      <b className="font-bold text-ink">{progress.count}</b>
                      {progress.word}
                    </span>
                  </span>
                </Link>
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
  return (
    <ScreenSkeleton
      title="노트"
      topLevel
      actions={actions}
      search={
        rows.length > 0 && (
          <SearchField
            ref={field}
            label="노트 검색"
            value={search}
            onChange={(event) => {
              setSearch(event.target.value);
              // A row the search brings back is drawn anew, and its paint has already spread.
              setLeft(null);
            }}
            onBlur={writeSearch}
          />
        )
      }
    >
      {list}
    </ScreenSkeleton>
  );
}

/**
 * A row's second line, its count apart since it is drawn in bold: the mastered of [cards], or those
 * being learned while none is mastered; "n장" alone for no card and for an unknown [mastered].
 */
function progressOf(cards: number, mastered: number | null, learning: number) {
  if (cards === 0 || mastered === null) return { of: `${String(cards)}장`, count: "", word: "" };
  const started = mastered === 0 && learning > 0;
  return {
    of: `${String(cards)}장 중 `,
    count: `${String(started ? learning : mastered)}장`,
    word: started ? " 외우는 중" : " 익힘",
  };
}
