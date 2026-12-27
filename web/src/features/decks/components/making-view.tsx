"use client";

import { useState } from "react";

import { Mascot } from "@/design/brand";
import { buttonClass } from "@/design/button";
import { cardsRead, type Photo } from "../hooks/use-photo-reading";
import { areOfPdf, describeProgress, nameOf } from "../photo-name";
import { MakingScreen } from "./making-screen";
import { LargePhoto, PhotoStrip } from "./photo-strip";

const privacyNote = "카드를 만드는 데만 쓰고 서버에 남기지 않아요";
/** The web's job lives in the tab, so the screen says what ends it. */
const tabNote = "이 탭을 닫거나 새로 고치면 읽기를 멈춰요";

/** "카드를 만들고 있어요": what heads the screen and its dialog. */
export const makingTitle = "카드를 만들고 있어요";

/**
 * The [photos] of the batch while cards are made of them, as the phone's `MakingView`: one large,
 * and how far the reading is beside the mascot. With several, a strip marks each read or failed.
 * The cards there are already can be [showCards]n, and [cancel] sends no more photos.
 */
export function MakingView({
  photos,
  several,
  note,
  cards,
  showCards,
  cancel,
  openPhoto,
  close,
}: {
  photos: Photo[];
  /** Whether the import holds more than one photo. */
  several: boolean;
  /** How many photos the user's allowance left out, in words; empty for none. */
  note: string;
  /** How many cards are made so far. */
  cards: number;
  showCards: () => void;
  /** Null once every photo is sent and some are read, so nothing is left to stop. */
  cancel: (() => void) | null;
  openPhoto: (photo: string) => void;
  close: () => void;
}) {
  // The photo the user chose to see; until then the one being read is shown.
  const [chosen, setChosen] = useState<string | null>(null);
  const shown =
    photos.find((photo) => photo.id === chosen) ??
    photos.find((photo) => photo.state.kind === "reading") ??
    photos.find((photo) => photo.state.kind === "waiting") ??
    photos.at(-1);
  const read = photos.filter((photo) => photo.state.kind === "read").length;
  const ofPdf = areOfPdf(photos);
  const status = several
    ? describeProgress(photos, read)
    : `${ofPdf && shown ? nameOf(shown, 0) : "사진"}을 읽는 중`;
  return (
    <MakingScreen
      title={makingTitle}
      lines={
        <div className="mt-1 mb-4 text-note break-keep text-muted">
          <p>
            {ofPdf ? "파일은" : "사진은"} {privacyNote}
          </p>
          <p>{tabNote}</p>
          {note && <p role="status">{note}</p>}
        </div>
      }
      close={close}
      actions={
        <div className="flex gap-3 px-gutter lg:px-0">
          {cancel && (
            <button
              type="button"
              onClick={cancel}
              className={`${buttonClass("flat", "flat")} ${cards > 0 ? "shrink-0" : "flex-1"}`}
            >
              취소
            </button>
          )}
          {cards > 0 && (
            <button
              type="button"
              onClick={showCards}
              className={`${buttonClass("flat", "flat")} flex-1`}
            >
              카드 {cards}장 먼저 보기
            </button>
          )}
        </div>
      }
    >
      {shown && (
        <LargePhoto
          url={shown.url}
          label={`${nameOf(shown, photos.indexOf(shown))} 크게 보기`}
          open={() => {
            openPhoto(shown.id);
          }}
        />
      )}
      {several && shown && <PhotoStrip photos={photos} shown={shown.id} show={setChosen} marked />}
      <div className="flex shrink-0 items-center gap-3 pt-5">
        <Mascot expression="thinking" still className="size-13 shrink-0" />
        <div className="flex min-w-0 flex-1 flex-col gap-2">
          <p aria-live="polite" className="text-body font-semibold break-keep">
            {status}
          </p>
          <div
            role="progressbar"
            aria-label={makingTitle}
            aria-valuemin={several ? 0 : undefined}
            aria-valuemax={several ? photos.length : undefined}
            aria-valuenow={several ? read : undefined}
            className="h-1.5 overflow-hidden rounded-full bg-line"
          >
            <div
              className={`h-full rounded-full bg-accent ${several ? "" : "motion-safe:animate-skeleton"}`}
              style={{ width: several ? `${String((100 * read) / photos.length)}%` : "100%" }}
            />
          </div>
        </div>
      </div>
    </MakingScreen>
  );
}

/** How many cards [photos] gave. */
export function countCards(photos: Photo[]): number {
  return photos.reduce((sum, photo) => sum + cardsRead(photo).length, 0);
}
