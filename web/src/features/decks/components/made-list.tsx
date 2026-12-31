"use client";

import { useEffect, useRef } from "react";

import { AppIcon } from "@/design/app-icon";

import { cardsRead, type Photo } from "../hooks/use-photo-reading";
import type { Candidate } from "../photo-candidates";
import {
  describeFailure,
  describeRetake,
  isRetryable,
  notCounted,
  sharedFailure,
} from "../photo-failure";
import { cardsOf, type Section, type SectionForm } from "../section-form";
import { areOfPdf, nameOf, noCardsFrom } from "../photo-name";
import type { UnreadPlace } from "../unread-place";
import { MadeCard } from "./made-card";
import { type PanelAction, PhotoPanel, PhotoPile, PlacePhoto } from "./photo-panel";
import { UnreadLine } from "./unread-line";

/** One read photo's part of the list. */
export type PhotoGroup = { photo: Photo; sections: Section[] };

/** What a section is about, "판별 · topic" for its identify cards. */
export function topicOf({ identify, topic }: Section): string {
  return identify ? `판별 · ${topic}` : topic || "카드";
}

/**
 * The cards made, as the phone's `ImportListView` lists them: what of the photos was not read,
 * then each card. Several photos' stand under a heading each, collapsible, and several topics'
 * under theirs.
 */
export function MadeList({
  groups,
  photos,
  reread,
  failed,
  uncounted,
  retryFailed,
  dropFailed,
  formOf,
  collapsed,
  toggleGroup,
  included,
  inDeck,
  changed,
  include,
  edit,
  openPhoto,
  placeNote,
  placeActions,
}: {
  groups: PhotoGroup[];
  /** Every photo picked, in order: one is called by its place among them. */
  photos: Photo[];
  /** The photo last read again, whose part is brought into sight. */
  reread: string | null;
  failed: Photo[];
  /** Whether the service counted none of [failed]. */
  uncounted: boolean;
  retryFailed: () => void;
  dropFailed: () => void;
  formOf: (section: Section) => SectionForm;
  /** The photos whose groups are collapsed, by id. */
  collapsed: ReadonlySet<string>;
  toggleGroup: (photo: string) => void;
  /** Whether a card is saved, and whether the chosen deck already holds it. */
  included: (card: Candidate, section: Section) => boolean;
  inDeck: (card: Candidate, section: Section) => boolean;
  /** Whether the last refinement made or changed the card. */
  changed: (card: Candidate) => boolean;
  include: (card: Candidate) => void;
  edit: (card: Candidate, section: Section) => void;
  openPhoto: (photo: string) => void;
  /** Why a photo with a place not read cannot be read again, where that is to be said. */
  placeNote: (photo: Photo) => string | undefined;
  /** What can be done about a place of a photo that was not read. */
  placeActions: (photo: Photo, place: UnreadPlace) => PanelAction[];
}) {
  const several = groups.length > 1;
  const placeOf = (photo: Photo) => photo.page ?? photos.indexOf(photo) + 1;
  const nameAt = (photo: Photo) => nameOf(photo, photos.indexOf(photo));
  const unread = several
    ? groups.flatMap(({ photo }) =>
        photo.unread.length ? [{ photo, number: placeOf(photo) }] : [],
      )
    : [];
  // Where each photo's part of the list starts.
  const parts = useRef(new Map<string, HTMLElement>());
  const show = (photo: string) => {
    const part = parts.current.get(photo);
    if (part && "scrollIntoView" in part) part.scrollIntoView({ block: "start" });
  };
  const shownReread = useRef(reread);
  useEffect(() => {
    if (reread && reread !== shownReread.current) show(reread);
    shownReread.current = reread;
  }, [reread]);
  return (
    <div className="@container flex min-w-0 flex-col pt-3">
      {unread[0] && (
        <UnreadLine
          numbers={unread.map(({ number }) => number)}
          ofPdf={areOfPdf(unread.map(({ photo }) => photo))}
          press={() => {
            const first = unread[0];
            if (first && collapsed.has(first.photo.id)) toggleGroup(first.photo.id);
            if (first) show(first.photo.id);
          }}
        />
      )}
      {failed.length > 0 && (
        <FailedPanel
          photos={failed}
          numbers={failed.map(placeOf)}
          uncounted={uncounted}
          retry={retryFailed}
          drop={dropFailed}
        />
      )}
      {groups.map(({ photo, sections }) => {
        const [place] = photo.unread;
        const expanded = !several || !collapsed.has(photo.id);
        return (
          <section
            key={photo.id}
            aria-label={several ? nameAt(photo) : undefined}
            ref={(part) => {
              if (part) parts.current.set(photo.id, part);
              else parts.current.delete(photo.id);
            }}
          >
            {several && (
              <GroupHeader
                photo={photo}
                name={nameAt(photo)}
                shared={groups
                  .flatMap((group) => cardsRead(group.photo))
                  .reduce((sum, card) => sum + (card.alsoOn?.includes(photo.id) ? 1 : 0), 0)}
                expanded={expanded}
                toggle={() => {
                  toggleGroup(photo.id);
                }}
                open={() => {
                  openPhoto(photo.id);
                }}
              />
            )}
            {photo.cut && (
              <PhotoPanel
                picture={<PhotoPile urls={[photo.url]} />}
                message="카드가 많아 일부만 만들었어요"
              />
            )}
            {place && (
              <PhotoPanel
                note={placeNote(photo)}
                picture={
                  <PlacePhoto
                    url={photo.url}
                    place={place}
                    label={`${nameAt(photo)} 크게 보기`}
                    className="h-13 w-18"
                    open={() => {
                      openPhoto(photo.id);
                    }}
                  />
                }
                message={`못 읽은 글씨가 ${String(photo.unread.length)}곳 있어요`}
                actions={placeActions(photo, place)}
              />
            )}
            {expanded &&
              sections.map((section) => (
                <div key={section.id} className="pb-1">
                  {sections.length > 1 && (
                    <h4 className="px-1 py-3 text-note break-keep text-muted">
                      {topicOf(section)} {section.cards.length}
                    </h4>
                  )}
                  <ul>
                    {section.cards.map((card) => (
                      <MadeCard
                        key={card.id}
                        blocks={cardsOf(card, formOf(section))[0]?.blocks ?? []}
                        included={included(card, section)}
                        inDeck={inDeck(card, section)}
                        changed={changed(card)}
                        include={() => {
                          include(card);
                        }}
                        edit={() => {
                          edit(card, section);
                        }}
                      />
                    ))}
                  </ul>
                </div>
              ))}
          </section>
        );
      })}
    </div>
  );
}

/** The photos that gave no card, with why where one reason is all theirs. */
function FailedPanel({
  photos,
  numbers,
  uncounted,
  retry,
  drop,
}: {
  photos: Photo[];
  /** The places or PDF pages [photos] are called by. */
  numbers: number[];
  uncounted: boolean;
  retry: () => void;
  drop: () => void;
}) {
  const failures = photos.flatMap(({ state }) => (state.kind === "failed" ? [state.failure] : []));
  const shared = sharedFailure(failures);
  return (
    <PhotoPanel
      picture={<PhotoPile urls={photos.map(({ url }) => url)} />}
      message={noCardsFrom(numbers, areOfPdf(photos))}
      note={
        shared.kind === "model" || shared.kind === "service"
          ? uncounted
            ? notCounted
            : undefined
          : shared.kind === "noCards" && shared.unread
            ? describeRetake(areOfPdf(photos))
            : describeFailure(shared, areOfPdf(photos))
      }
      actions={[
        ...(failures.some(isRetryable) ? [{ label: "다시 시도", press: retry }] : []),
        { label: "빼기", press: drop },
      ]}
    />
  );
}

/** One photo's heading: its thumbnail, "사진 n" and its cards, and the chevron that folds them. */
function GroupHeader({
  photo,
  name,
  shared,
  expanded,
  toggle,
  open,
}: {
  photo: Photo;
  name: string;
  /** How many more of its cards stand under another photo. */
  shared: number;
  expanded: boolean;
  toggle: () => void;
  open: () => void;
}) {
  const count = cardsRead(photo).length;
  const cards =
    shared > 0
      ? `카드 ${String(count)}장, 겹친 ${String(shared)}장은 합쳤어요`
      : `카드 ${String(count)}장`;
  return (
    <div className="flex items-center gap-2 pt-2 pb-2">
      <button
        type="button"
        aria-label={`${name} 크게 보기`}
        onClick={open}
        className="h-14 w-12 shrink-0 cursor-zoom-in rounded-chip bg-hairline bg-cover bg-top outline-offset-2 outline-ink focus-visible:outline-2"
        style={{ backgroundImage: `url(${photo.url})` }}
      />
      <h3 className="min-w-0 flex-1">
        <button
          type="button"
          aria-label={`${name}, ${cards}`}
          aria-expanded={expanded}
          onClick={toggle}
          className="pressable flex min-h-tap-target w-full items-center gap-3 rounded-field px-1 text-left outline-ink focus-visible:outline-2"
        >
          <span className="flex min-w-0 flex-1 flex-col">
            <span className="text-body-strong">{name}</span>
            <span className="text-note text-ink-2">{cards}</span>
          </span>
          <AppIcon
            name={expanded ? "chevron-up" : "chevron-down"}
            className="size-small-icon text-ink-2"
          />
        </button>
      </h3>
    </div>
  );
}
