"use client";

import { useState, useTransition } from "react";

import { buttonClass } from "@/design/button";

import {
  giftDayLabel,
  type GiftKind,
  giftLimits,
  giftUnanswered,
  lastGiftDay,
  offersNextMonth,
} from "../gift-terms";
import { giveGift, type GiveGiftState } from "../give-gift";
import { field, formInput, formLine, group } from "./admin-section";
import { ReauthButton } from "./reauth-button";

/** A call that never reached the web server, which may have given. */
const unanswered: GiveGiftState = {
  message: giftUnanswered,
  outcome: "unsettled",
};

const kinds: readonly (readonly [GiftKind, string])[] = [
  ["plus", "플러스 며칠"],
  ["photos", "사진 몇 장"],
];

/**
 * Gives a user days of Plus or photos, the content of the sheet 지급하기 opens: the last day shows
 * before it is given. [plusEndsAt] is where the Plus gifts the user holds end. A gift given
 * answers [onGiven] with its sentence; every other answer shows here, over the values typed.
 */
export function GiftForm({
  userId,
  plusEndsAt,
  onGiven,
}: {
  userId: string;
  plusEndsAt: number | null;
  onGiven: (message: string) => void;
}) {
  const [kind, setKind] = useState<GiftKind>("plus");
  const [amount, setAmount] = useState("");
  const [reason, setReason] = useState("");
  const [nextMonth, setNextMonth] = useState(false);
  const [requestId, setRequestId] = useState(() => crypto.randomUUID());
  const [answer, setAnswer] = useState<GiveGiftState | null>(null);
  const [pending, startTransition] = useTransition();
  // The sheet opens in the browser, never in the server's render.
  const [now] = useState(() => Date.now());
  const count = Number(amount);
  const counted = Number.isInteger(count) && count >= 1 && count <= giftLimits[kind];
  const until =
    kind === "photos"
      ? lastGiftDay({ kind, nextMonth }, now)
      : counted
        ? lastGiftDay({ kind, days: count, plusEndsAt }, now)
        : null;
  return (
    <form
      aria-label="선물 지급"
      className="flex flex-col gap-3 pt-2"
      onSubmit={(event) => {
        event.preventDefault();
        const form = new FormData(event.currentTarget);
        startTransition(async () => {
          const state = await giveGift(form).catch(() => unanswered);
          // After an await a state update is no longer part of the transition: inside one, the
          // sheet closes with the list the action refreshed, and the button waits until then.
          startTransition(() => {
            if (state.outcome === "given") {
              onGiven(state.message);
              return;
            }
            setAnswer(state);
            if (state.outcome !== "unsettled") setRequestId(crypto.randomUUID());
          });
        });
      }}
    >
      <input type="hidden" name="user" value={userId} />
      <input type="hidden" name="request_id" value={requestId} />
      <fieldset className={group}>
        <legend className="sr-only">지급할 것</legend>
        {kinds.map(([value, label]) => (
          <label key={value} className={formLine}>
            <span className="text-body">{label}</span>
            <input
              type="radio"
              name="kind"
              value={value}
              checked={kind === value}
              onChange={() => {
                setKind(value);
              }}
              className="size-4.5 accent-ink"
            />
          </label>
        ))}
      </fieldset>
      <div className={group}>
        <label className={formLine}>
          <span className="text-body">
            {kind === "plus" ? "날 수" : "장 수"} (1~{giftLimits[kind]})
          </span>
          <input
            type="number"
            name="amount"
            required
            min={1}
            max={giftLimits[kind]}
            value={amount}
            onChange={(event) => {
              setAmount(event.target.value);
            }}
            className={`${field} ${formInput} w-24`}
          />
        </label>
        {kind === "photos" && offersNextMonth(now) && (
          <label className={formLine}>
            <span className="text-body">언제까지</span>
            <select
              name="next_month"
              value={String(nextMonth)}
              onChange={(event) => {
                setNextMonth(event.target.value === "true");
              }}
              className={`${field} ${formInput}`}
            >
              <option value="false">이번 달 말까지</option>
              <option value="true">다음 달 말까지</option>
            </select>
          </label>
        )}
        <label className="flex flex-col gap-1 px-4 py-3">
          <span className="text-body">이유 (관리자만 봐요)</span>
          <textarea
            name="reason"
            required
            maxLength={500}
            rows={2}
            value={reason}
            onChange={(event) => {
              setReason(event.target.value);
            }}
            className={`${field} bg-ground p-3`}
          />
        </label>
      </div>
      {until !== null && (
        <p className="px-1 text-caption text-muted">{giftDayLabel(until)} 밤 12시(서울)까지예요.</p>
      )}
      <p role="status" className="px-1 text-caption text-muted empty:hidden">
        {answer?.message}
      </p>
      {answer?.outcome === "reauth" && <ReauthButton />}
      <button type="submit" disabled={pending} className={`${buttonClass("primary", "cta")} mt-2`}>
        지급
      </button>
    </form>
  );
}
