"use client";

import { Fragment, type ReactNode } from "react";

import type { Photo } from "../hooks/use-photo-reading";
import { clauseBreak, describeNoCards, type PhotoFailure } from "../photo-failure";
import { nameOf } from "../photo-name";
import { MakingScreen } from "./making-screen";
import { LargePhoto } from "./photo-strip";

/**
 * No card came of the photos, as the phone's `FailureView`: why, the [photo] where there is one,
 * and what can be done, the best way last, at the foot, as the phone's bottom pair has its primary.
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
        <p role="alert" className="mt-1 text-note break-keep text-muted">
          {body.split("\n").map((line, row) => (
            <span key={line} className="block">
              {row > 0 && " "}
              {/* A clause too long for the line's rest starts a new one whole. */}
              {line.split(`${clauseBreak} `).map((clause, at) => (
                <Fragment key={clause}>
                  {at > 0 && " "}
                  <span className="inline-block">{clause}</span>
                </Fragment>
              ))}
            </span>
          ))}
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
