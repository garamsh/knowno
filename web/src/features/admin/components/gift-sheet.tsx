"use client";

import { useState } from "react";

import { Sheet } from "@/design/sheet";

import { button } from "./admin-section";
import { GiftForm } from "./gift-form";

/**
 * 지급하기 and the gift form it opens in the shared sheet. A gift given closes the sheet, and the
 * sentence saying so stays under the button, over the list that now holds the gift.
 */
export function GiftSheet({
  userId,
  email,
  plusEndsAt,
}: {
  userId: string;
  email: string;
  plusEndsAt: number | null;
}) {
  const [open, setOpen] = useState(false);
  const [given, setGiven] = useState<string | null>(null);
  return (
    <>
      <button
        type="button"
        onClick={() => {
          setGiven(null);
          setOpen(true);
        }}
        className={button.row}
      >
        지급하기
      </button>
      <p role="status" className="pt-1 text-caption text-muted empty:hidden">
        {given}
      </p>
      {open && (
        <Sheet
          title="지급하기"
          description={email}
          close={() => {
            setOpen(false);
          }}
        >
          <GiftForm
            userId={userId}
            plusEndsAt={plusEndsAt}
            onGiven={(message) => {
              setGiven(message);
              setOpen(false);
            }}
          />
        </Sheet>
      )}
    </>
  );
}
