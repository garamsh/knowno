"use client";

import { useEffect, useRef, useState } from "react";
import { Plus } from "lucide-react";
import { useRouter } from "next/navigation";
import type { Deck } from "../library";
import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { raised } from "@/design/row-menu";
import { useFragmentArrival } from "@/design/use-address";
import { CardEditor } from "./card-editor";
import { AddingSheet } from "./adding-sheet";
import { NewNote } from "./new-note";
import { PhotoSourceSheet } from "./photo-source";
import { type Picked, usePhotoImports } from "./photo-imports";
import { SpreadsheetImport } from "./spreadsheet-import";

/**
 * With [deck], "+ 카드 추가" beside the note's ⋯, which opens the 카드 추가 sheet of the ways to add
 * a card (ADR 0150) and what each opens, open on arrival with `#adding`, in the tonal fill, the
 * brand tint under an accent label on the edge a quiet button sits on, 44 high. Without one, the
 * icon of a new note alone, named "새 노트", beside the 노트 page's title, which opens 새 노트. Each
 * is as the phone's header action.
 */
export function AuthoringButton({ deck }: { deck?: Deck }) {
  const [screen, setScreen] = useState<"options" | "photos" | "manual" | "file" | "name" | null>(
    null,
  );
  // `#adding` opens the sheet once, and leaves the address as it does.
  useFragmentArrival("adding", () => {
    if (deck) setScreen("options");
  });
  const imports = usePhotoImports();
  const router = useRouter();
  // An import left reading outlives this button; its other ways open here while it is shown, else
  // on the note's page with its 카드 추가 sheet up.
  const mounted = useRef(false);
  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
    };
  }, []);
  function pick(picked: Picked) {
    if (!deck) return;
    setScreen(null);
    imports.start(deck, picked, (way) => {
      if (mounted.current) setScreen(way);
      else router.push(`/decks/${deck.id}#adding`);
    });
  }
  function pickPhotos(files: File[], camera: boolean) {
    pick({ files, camera });
  }
  return (
    <>
      <button
        type="button"
        onClick={() => {
          setScreen(deck ? "options" : "name");
        }}
        aria-label={deck ? undefined : "새 노트"}
        className={deck ? `${buttonClass("tonal", "header")} shrink-0` : raised}
      >
        {deck ? (
          <>
            <Plus aria-hidden className="size-5" strokeWidth={2.6} />
            카드 추가
          </>
        ) : (
          <AppIcon name="note-add" />
        )}
      </button>
      {screen === "options" && deck && (
        <AddingSheet
          importing={imports.open}
          pick={pickPhotos}
          pickPdf={(pdf) => {
            pick({ pdf });
          }}
          open={setScreen}
          close={() => {
            setScreen(null);
          }}
        />
      )}
      {screen === "photos" && deck && (
        <PhotoSourceSheet
          title="사진"
          multiple
          pick={pickPhotos}
          close={() => {
            setScreen(null);
          }}
        />
      )}
      {screen === "name" && (
        <NewNote
          close={() => {
            setScreen(null);
          }}
        />
      )}
      {screen === "manual" && deck && (
        <CardEditor
          deck={deck}
          close={() => {
            setScreen(null);
          }}
        />
      )}
      {screen === "file" && deck && (
        <SpreadsheetImport
          deck={deck}
          close={() => {
            setScreen(null);
          }}
        />
      )}
    </>
  );
}
