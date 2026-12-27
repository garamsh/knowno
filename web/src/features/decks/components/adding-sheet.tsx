"use client";

import { FileText, Image as PhotoIcon, Pencil, Table2 } from "lucide-react";
import Link from "next/link";
import { useEffect, useState } from "react";

import { buttonClass } from "@/design/button";
import { Sheet } from "@/design/sheet";
import { readAllowance } from "../actions";
import { type Allowance, describeAllowance, describeUsedUp } from "../photo-allowance";
import { PdfSource } from "./pdf-source";
import { PhotoSourceButton } from "./photo-source";

/** Whether "PDF 파일" was offered the last time it was known, so that its place is kept until it is. */
let pdfOffered = true;

/**
 * "카드 추가": the ways to add a card, "사진" first with what is left of the period's photos, or, with
 * none left, when there are some again and, on 무료, "플러스 알아보기". An import under way,
 * [importing], is opened in place of picking photos for another. "PDF 파일" stands while the service
 * takes PDFs.
 */
export function AddingSheet({
  importing,
  pick,
  pickPdf,
  open,
  close,
}: {
  importing: (() => void) | null;
  pick: (files: File[], camera: boolean) => void;
  pickPdf: (file: File) => void;
  open: (screen: "photos" | "manual" | "file") => void;
  close: () => void;
}) {
  // Undefined until the service has answered, or could not.
  const [read, setRead] = useState<Allowance | null>();
  const allowance = read ?? null;
  const [keepPlace] = useState(() => pdfOffered);
  useEffect(() => {
    let current = true;
    void readAllowance()
      .catch(() => null)
      .then((answer) => {
        if (!current) return;
        if (answer) pdfOffered = answer.pdf !== null;
        setRead(answer);
      });
    return () => {
      current = false;
    };
  }, []);
  const usedUp = importing ? null : describeUsedUp(allowance, new Date());
  const line = usedUp ? null : describeAllowance(allowance);
  const photos = (
    <>
      <PhotoIcon aria-hidden className="size-6 shrink-0" />
      사진
    </>
  );
  const look = `${buttonClass("primary", "cta")} w-full`;
  return (
    <Sheet title="카드 추가" close={close}>
      {/* The line keeps its height while it is read, so nothing under it moves. */}
      <p aria-live="polite" className={usedUp ? "" : "mb-4 min-h-5.5 text-note text-muted"}>
        {line}
      </p>
      <div className="flex flex-col gap-3 pb-2">
        {usedUp ? (
          <>
            <p className="rounded-field bg-brand-tint px-4 py-4 text-note break-keep">
              <span className="block text-body-strong">{usedUp.title}</span>
              <span className="block text-ink-2">{usedUp.body}</span>
            </p>
            {allowance?.kind === "limited" && allowance.free && (
              <Link href="/account" className={look}>
                플러스 알아보기
              </Link>
            )}
          </>
        ) : importing ? (
          <button
            type="button"
            onClick={() => {
              close();
              importing();
            }}
            className={look}
          >
            {photos}
          </button>
        ) : (
          <PhotoSourceButton
            label="사진"
            multiple
            ask={() => {
              open("photos");
            }}
            pick={pick}
            className={look}
          >
            {photos}
          </PhotoSourceButton>
        )}
        <div className="divide-y divide-hairline overflow-hidden rounded-group bg-surface">
          {allowance?.pdf && !usedUp && !importing && (
            <PdfSource
              pick={pickPdf}
              className={`${rowClass} focus-within:outline-2 focus-within:-outline-offset-2`}
            >
              <FileText aria-hidden className="size-6 shrink-0 text-ink-2" />
              PDF 파일
            </PdfSource>
          )}
          {read === undefined && keepPlace && !importing && (
            <div aria-hidden className="min-h-cta" />
          )}
          {(
            [
              { label: "엑셀·CSV 파일", screen: "file", Icon: Table2 },
              { label: "직접 입력", screen: "manual", Icon: Pencil },
            ] as const
          ).map(({ label, screen, Icon }) => (
            <button
              key={label}
              type="button"
              onClick={() => {
                open(screen);
              }}
              className={`${rowClass} focus-visible:outline-2 focus-visible:-outline-offset-2`}
            >
              <Icon aria-hidden className="size-6 shrink-0 text-ink-2" />
              {label}
            </button>
          ))}
        </div>
      </div>
    </Sheet>
  );
}

const rowClass =
  "pressable flex min-h-cta w-full items-center gap-4 px-4 text-left text-body-strong outline-ink";
