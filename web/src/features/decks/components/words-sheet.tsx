"use client";

import { type ReactNode, useState } from "react";

import { buttonClass } from "@/design/button";
import { Sheet } from "@/design/sheet";

/**
 * A sheet of one tall field, whose [action] waits for words in it, under the [title], what it is
 * for and a [picture]. [keep] hears every change, so that a sheet opened again holds the [draft].
 */
export function WordsSheet({
  title,
  body,
  label,
  hint,
  action,
  maxLength,
  draft,
  keep,
  picture,
  done,
  close,
}: {
  title: string;
  body: string;
  /** The field's name to a screen reader. */
  label: string;
  hint?: string;
  action: string;
  maxLength: number;
  draft: string;
  keep: (draft: string) => void;
  picture?: ReactNode;
  done: (words: string) => void;
  close: () => void;
}) {
  const [words, setWords] = useState(draft);
  return (
    <Sheet title={title} description={body} close={close}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          if (words.trim()) done(words.trim());
        }}
        className="mt-4 flex flex-col gap-3"
      >
        {picture}
        <textarea
          autoFocus
          aria-label={label}
          placeholder={hint}
          rows={3}
          maxLength={maxLength}
          value={words}
          onChange={(event) => {
            setWords(event.target.value);
            keep(event.target.value);
          }}
          className="w-full resize-y rounded-field border border-outline bg-surface field-padding text-body text-ink placeholder:text-muted focus:outline-2 focus:outline-accent"
        />
        <button disabled={!words.trim()} className={buttonClass("primary", "cta")}>
          {action}
        </button>
      </form>
    </Sheet>
  );
}
