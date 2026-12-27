"use client";

import { type ReactNode, useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { Sheet } from "@/design/sheet";
import type { CellsDraft } from "../authoring";
import { describeContent, parseCells, sidesOf } from "../card-content";
import { reportReasons } from "../report-reason";

/**
 * Asks which of [cards], made by a model, is reported, where there are several, and then why, and
 * hands both to [send].
 */
export function CardReport({
  cards,
  send,
  close,
}: {
  cards: CellsDraft[];
  send: (reason: string, card: CellsDraft) => void;
  close: () => void;
}) {
  const [card, setCard] = useState(cards.length === 1 ? cards[0] : undefined);
  const [picked, setPicked] = useState<CellsDraft>();
  const [reason, setReason] = useState<string>();
  if (!card)
    return (
      <Sheet key="card" title="신고할 카드" close={close}>
        <Choices label="신고할 카드">
          {cards.map((item) => {
            const { front, back } = sidesOf(parseCells(item.blocks) ?? []);
            return (
              <Choice
                key={item.id}
                checked={item === picked}
                pick={() => {
                  setPicked(item);
                }}
              >
                <span className="line-clamp-2">{describeContent(front)}</span>
                <span className="line-clamp-2 text-muted">{describeContent(back)}</span>
              </Choice>
            );
          })}
        </Choices>
        <button
          type="button"
          disabled={!picked}
          onClick={() => {
            setCard(picked);
          }}
          className={`${buttonClass("primary", "cta")} mt-4 w-full`}
        >
          다음
        </button>
      </Sheet>
    );
  return (
    <Sheet
      key="reason"
      title="신고 이유"
      description="고른 카드의 내용도 함께 보내요"
      close={close}
    >
      <Choices label="신고 이유">
        {reportReasons.map(([value, label]) => (
          <Choice
            key={value}
            checked={value === reason}
            pick={() => {
              setReason(value);
            }}
          >
            {label}
          </Choice>
        ))}
      </Choices>
      <button
        type="button"
        disabled={!reason}
        onClick={() => {
          if (reason) send(reason, card);
        }}
        className={`${buttonClass("primary", "cta")} mt-4 w-full`}
      >
        신고
      </button>
    </Sheet>
  );
}

function Choices({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div
      role="radiogroup"
      aria-label={label}
      className="mt-2 divide-y divide-hairline overflow-hidden rounded-group bg-surface"
    >
      {children}
    </div>
  );
}

function Choice({
  checked,
  pick,
  children,
}: {
  checked: boolean;
  pick: () => void;
  children: ReactNode;
}) {
  return (
    <button
      type="button"
      role="radio"
      aria-checked={checked}
      onClick={pick}
      className="pressable flex min-h-button w-full items-center gap-3 px-4 py-3 text-left text-body break-keep"
    >
      <span className="flex min-w-0 flex-1 flex-col wrap-anywhere">{children}</span>
      {checked && <AppIcon name="check" className="size-small-icon text-ink" />}
    </button>
  );
}
