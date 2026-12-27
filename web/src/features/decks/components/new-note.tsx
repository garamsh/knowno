"use client";

import { useRouter } from "next/navigation";
import { useEffect, useRef, useState, useTransition } from "react";
import { v7 } from "uuid";

import { buttonClass } from "@/design/button";
import { Sheet } from "@/design/sheet";
import { leaveThen } from "@/design/use-back-entry";

import { createDeck } from "../actions";
import { type Cover, coverOf } from "../cover";
import { CoverChoices } from "./cover-choices";
import { CoverTile } from "./cover-tile";

/** How long the typing rests before the cover follows the name, so it does not change with every letter. */
const rest = 300;

/**
 * 새 노트, as the phone's (ADR 0337): the note's name over "만들기", which makes it and opens it.
 * The cover over the name is the one the note will get, unpainted; "표지 바꾸기" shows the covers
 * in the same sheet, and the one chosen there no longer changes with the name. Only a cover chosen
 * is stored; a retry keeps the note's id, so it makes no second note.
 */
export function NewNote({ close }: { close: () => void }) {
  const [name, setName] = useState("");
  const [id] = useState(() => v7());
  const [named, setNamed] = useState(() => coverOf({ id, name: "" }));
  const [chosen, setChosen] = useState<Cover | null>(null);
  const [choosing, setChoosing] = useState(false);
  const [message, setMessage] = useState("");
  const [pending, start] = useTransition();
  const busy = useRef(false);
  const router = useRouter();
  const nameField = useRef<HTMLInputElement>(null);
  const typed = name.trim();
  // On opening, after the dialog's focusing steps, which would move an autofocus away, and on
  // coming back from the covers.
  useEffect(() => {
    if (!choosing) nameField.current?.focus();
  }, [choosing]);
  useEffect(() => {
    const resting = setTimeout(() => {
      setNamed(coverOf({ id, name: typed }));
    }, rest);
    return () => {
      clearTimeout(resting);
    };
  }, [id, typed]);
  function make() {
    if (busy.current || !typed) return;
    busy.current = true;
    setMessage("");
    start(async () => {
      try {
        const result = await createDeck(id, typed, chosen ?? undefined);
        if (!result.saved) {
          setMessage(result.message);
          return;
        }
        leaveThen(() => {
          close();
          router.push(`/decks/${result.deckId}`);
        });
      } catch {
        setMessage("노트를 만들지 못했어요. 다시 시도해 주세요.");
      } finally {
        busy.current = false;
      }
    });
  }
  const back = () => {
    setChoosing(false);
  };
  return (
    <Sheet
      title={choosing ? "표지 바꾸기" : "새 노트"}
      description={choosing ? "외운 만큼 색이 칠해져요" : undefined}
      close={choosing ? back : close}
    >
      {choosing ? (
        <div className="pt-4 pb-2">
          <CoverChoices
            selected={chosen ?? named}
            choose={(cover) => {
              setChosen(cover);
              back();
            }}
          />
        </div>
      ) : (
        <form
          onSubmit={(event) => {
            event.preventDefault();
            make();
          }}
          className="flex flex-col gap-4 pb-2"
        >
          <button
            type="button"
            onClick={() => {
              setNamed(coverOf({ id, name: typed }));
              setChoosing(true);
            }}
            className="pressable flex cursor-pointer flex-col items-center gap-2 self-center rounded-cover focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ink"
          >
            <CoverTile cover={chosen ?? named} painted={0} size="size-cover-preview" />
            <span className="text-caption font-semibold text-accent">표지 바꾸기</span>
          </button>
          <input
            ref={nameField}
            aria-label="노트 이름"
            maxLength={500}
            placeholder="노트 이름"
            value={name}
            onChange={(event) => {
              setName(event.target.value);
            }}
            className="min-h-field w-full rounded-field border border-outline bg-surface px-4 text-body text-ink placeholder:text-muted focus:outline-2 focus:outline-accent"
          />
          {message && (
            <p role="alert" className="text-caption text-dont-know-text">
              {message}
            </p>
          )}
          <button
            disabled={!typed || pending}
            className={`${buttonClass("primary", "cta")} w-full`}
          >
            만들기
          </button>
        </form>
      )}
    </Sheet>
  );
}
