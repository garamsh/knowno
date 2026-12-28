"use client";

import type { ReactNode } from "react";

import type { Photo } from "../hooks/use-photo-reading";
import { describeNoCards, type PhotoFailure } from "../photo-failure";
import { nameOf } from "../photo-name";
import { MakingScreen } from "./making-screen";
import { LargePhoto } from "./photo-strip";

/**
 * No card came of the photos, as the phone's `FailureView`: why, the [photo] where there is one,
 * and what can be done, the best way first.
 */
export function NoCardsView({
  failure,
  ofPdf,
  uncounted,
  unread,
  photo,
  openPhoto,
  actions,
  close,
}: {
  failure: PhotoFailure;
  /** Whether what was read were pages of a PDF. */
  ofPdf: boolean;
  /** Whether the service counted none of them. */
  uncounted: boolean;
  /** That what was read was not read, in words. */
  unread: string;
  photo: Photo | undefined;
  openPhoto: (photo: string) => void;
  actions: ReactNode;
  close: () => void;
}) {
  const { title, body } = describeNoCards(failure, { ofPdf, uncounted, unread });
  return (
    <MakingScreen
      title={title}
      lines={
        <p role="alert" className="mt-1 text-note break-keep whitespace-pre-line text-muted">
          {body}
        </p>
      }
      close={close}
      actions={actions && <div className="flex flex-col gap-4 px-gutter lg:px-0">{actions}</div>}
    >
      {photo && (
        <div className="flex flex-1 flex-col pt-5">
          <LargePhoto
            url={photo.url}
            label={`${nameOf(photo, 0)} 크게 보기`}
            open={() => {
              openPhoto(photo.id);
            }}
          />
        </div>
      )}
    </MakingScreen>
  );
}
