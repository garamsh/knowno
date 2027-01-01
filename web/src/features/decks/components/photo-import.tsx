"use client";

import { useEffect, useRef, useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { v7 } from "uuid";
import { createDeck, savePhotoCards } from "../actions";
import { isRetakeable, isRetryable, sharedFailure } from "../photo-failure";
import { describeProgress, describeUnread, nameOf } from "../photo-name";
import type { Candidate } from "../photo-candidates";
import type { Deck } from "../library";
import type { CellsDraft } from "../authoring";
import { reportCard } from "../report-card";
import { cardsOf, isWhole, rememberForms, type Section, sectionsOf } from "../section-form";
import {
  cardsRead,
  type ChosenPhoto,
  maxPhotos,
  type Photo,
  usePhotoReading,
} from "../hooks/use-photo-reading";
import { usePhotoReview } from "../hooks/use-photo-review";
import { useImportOwner } from "../hooks/use-import-owner";
import { useRefinement } from "../hooks/use-refinement";
import { useReread } from "../hooks/use-reread";
import { maxAskChars, maxMaterialChars } from "../refinement";
import type { UnreadPlace } from "../unread-place";
import { AppIcon } from "@/design/app-icon";
import { leaveThen } from "@/design/use-back-entry";
import { buttonClass } from "@/design/button";
import { Confirm } from "@/design/confirm";
import { Sheet } from "@/design/sheet";
import { CardEditSheet } from "./card-fields";
import { CardReport } from "./card-report";
import { ImportBar } from "./import-bar";
import { NewTargetSheet, TargetSheet } from "./import-target";
import { MadeCardEditor } from "./made-card-editor";
import { MadeList, type PhotoGroup, topicOf } from "./made-list";
import { MakingScreen } from "./making-screen";
import { countCards, MakingView } from "./making-view";
import { NoCardsView } from "./no-cards-view";
import { PlacePhoto } from "./photo-panel";
import { PhotoPicker } from "./photo-picker";
import { LargePhoto, PhotoStrip } from "./photo-strip";
import { PhotoViewer } from "./photo-viewer";
import { ReadingBar } from "./reading-bar";
import { RefineRow, tellRefinement } from "./refine-row";
import { describeAlready, describeMonthUsed, RereadOffer, tellReread } from "./reread-offer";
import { type Told, ToldAction } from "./told";
import { SectionMenu } from "./section-menu";
import { WordsSheet } from "./words-sheet";

const pagesLabel = "다른 쪽 고르기";

const periodWords = { day: "오늘 ", month: "이번 달 " };

/**
 * A browser-bound photo job drawn as the phone's photo import: the photos while cards are made of
 * them, or why none was, then the list of cards made, whose cards go into [deck] or a new deck.
 * Where no card can come of a photo, [addInstead] leaves it for adding [deck]'s cards by hand or
 * from a spreadsheet. It reads on while not [shown], drawn then as the bar at the top of the page,
 * which [open] shows it from; its close and the browser's back [hide] it while photos are left to
 * read, and [close] ends it (ADR 0183), as signing out or in as another user does.
 */
export function PhotoImport({
  deck,
  camera,
  chosen,
  firstOwner,
  shown,
  open,
  hide,
  close,
  pickPages,
  addInstead,
}: {
  deck: Deck;
  camera: boolean;
  chosen: ChosenPhoto[];
  /** The user [chosen] is of already; null where the server could not say. */
  firstOwner: string | null;
  shown: boolean;
  open: () => void;
  hide: () => void;
  close: () => void;
  /** Goes back to the pages of the PDF [chosen] came of; null for photos. */
  pickPages: (() => void) | null;
  addInstead: (way: "manual" | "file") => void;
}) {
  const [message, setMessage] = useState("");
  const owner = useImportOwner(close, firstOwner);
  const { hidden, confirm } = owner;
  const {
    photos,
    batch,
    reading,
    jobFailure,
    note,
    showing,
    showCards,
    remove,
    addBatch,
    replace,
    retryFailed,
    uncounted,
    period,
    keepPartlyRead,
    stopSending,
    update,
    readCards,
    changeCards,
    changeCandidate,
  } = usePhotoReading(chosen, setMessage, owner);
  const [name, setName] = useState("");
  const [naming, setNaming] = useState(false);
  const [choosing, setChoosing] = useState(false);
  const [editing, setEditing] = useState<{ card: Candidate; section: Section } | null>(null);
  // What 버리기 goes on to do once the found cards may go; null while nothing asks.
  const [discarding, setDiscarding] = useState<(() => void) | null>(null);
  // The photo shown whole, the one beside the list, and the sheets of the refining.
  const [viewed, setViewed] = useState<string | null>(null);
  const [beside, setBeside] = useState<string | null>(null);
  const [asking, setAsking] = useState(false);
  const [choosingMore, setChoosingMore] = useState(false);
  const [writing, setWriting] = useState<{ photo: Photo; place: UnreadPlace } | null>(null);
  // What the user wrote, so that a sheet opened again after a failure holds it.
  const [asked, setAsked] = useState("");
  const [written, setWritten] = useState<ReadonlyMap<UnreadPlace, string>>(new Map());
  const [reporting, setReporting] = useState(false);
  const [reported, setReported] = useState("");
  const retakeInput = useRef<HTMLInputElement>(null);
  const [pending, start] = useTransition();
  const busy = useRef(false);
  // Whether the import ended, as on signing out, which a save under way neither goes on after nor
  // takes for its own to close.
  const ended = useRef(false);
  useEffect(() => {
    ended.current = false;
    return () => {
      ended.current = true;
    };
  }, []);
  const newDeckId = useRef(v7());
  const [created, setCreated] = useState(false);
  const router = useRouter();

  const read = photos.filter((photo) => photo.state.kind === "read");
  const failed = photos.filter((photo) => photo.state.kind === "failed");
  const groups: PhotoGroup[] = read.map((photo) => ({
    photo,
    sections: sectionsOf(photo.id, cardsRead(photo)),
  }));
  const sections = groups.flatMap((group) => group.sections);
  const found = countCards(read);
  const {
    target,
    chooseTarget,
    formOf,
    changeForm,
    inDeck,
    included,
    toSave,
    cardCount,
    collapsed,
    toggleGroup,
  } = usePhotoReview(deck.id, sections);
  const refinement = useRefinement(
    read,
    {
      read: readCards,
      change: changeCards,
      cardsOf: (card, photo) => {
        const section = sectionsOf(photo, [card])[0];
        return section ? cardsOf(card, formOf(section)) : [];
      },
    },
    (photo, unread) => {
      update(photo, { unread });
    },
    owner,
  );
  const reread = useReread(
    read,
    { read: readCards, change: changeCards },
    (photo, told) => {
      update(photo, told);
    },
    refinement.forget,
    owner,
  );
  // While any of these runs the others wait, and no card is added.
  const working = reading || refinement.refining !== null || reread.rereading;
  const refinable = groups
    .filter(({ photo }) => refinement.canRefine(photo))
    .flatMap((group) => group.sections)
    .flatMap((section) => section.cards.filter((card) => included(card, section)))
    .map((card) => card.id);
  const refinablePhotos = read.filter((photo) => refinement.canRefine(photo));
  // Does [then] at once, or once the user agrees that the found cards go.
  function discardThen(then: () => void) {
    if (found) setDiscarding(() => then);
    else then();
  }
  function leave() {
    // The cards being saved are neither lost nor left: the save closes the import itself.
    if (busy.current) return;
    discardThen(close);
  }
  /**
   * Sends no more photos and shows the cards there are, which those being read still join. With none
   * read whole, those read in part end there.
   */
  function cancel() {
    if (!read.length && !keepPartlyRead()) {
      close();
      return;
    }
    showCards();
    stopSending?.();
  }
  function retake(chosen: File[]) {
    refinement.forget();
    reread.forget();
    setBeside(null);
    replace(chosen);
  }
  /** Includes every card of [section], or leaves every one out when any is included. */
  function toggleSection(section: Section) {
    const include = !section.cards.some((card) => included(card, section));
    for (const card of section.cards) changeCandidate({ ...card, selected: include });
  }
  // Each card made, one left out too, as its section's form first writes it.
  const made = sections.flatMap((section) =>
    section.cards.flatMap((card) => cardsOf(card, formOf(section)).slice(0, 1)),
  );
  function sendReport(reason: string, card: CellsDraft) {
    setReporting(false);
    setReported("");
    void (async () => {
      if (!(await confirm())) return;
      try {
        setReported(await reportCard(reason, card.blocks));
      } catch {
        setReported("인터넷에 연결되지 않았어요. 연결을 확인하고 다시 시도해 주세요.");
      }
    })();
  }
  /** Adds the cards; a new deck is named first, in its own sheet, as the phone's save asks. */
  function add() {
    if (target === "new" && !created) setNaming(true);
    else save();
  }
  function save() {
    if (busy.current) return;
    busy.current = true;
    start(async () => {
      try {
        if (!(await confirm())) return;
        let deckId = target;
        if (target === "new") {
          deckId = newDeckId.current;
          if (!created) {
            const result = await createDeck(deckId, name);
            if (!result.saved) {
              setMessage(result.message);
              return;
            }
            setCreated(true);
          }
        }
        setNaming(false);
        for (let offset = 0; offset < toSave.length; offset += 25) {
          if (ended.current) return;
          const result = await savePhotoCards(deckId, toSave.slice(offset, offset + 25));
          if (!result.saved) {
            setMessage(result.message);
            return;
          }
        }
        if (ended.current) return;
        rememberForms(
          deckId,
          Object.fromEntries(sections.map((section) => [section.key, formOf(section)])),
        );
        leaveThen(() => {
          close();
          router.push(`/decks/${deckId}`);
        });
      } catch {
        setMessage("카드를 저장하지 못했어요. 다시 시도해 주세요.");
      } finally {
        busy.current = false;
      }
    });
  }

  const failure =
    jobFailure ??
    (photos.length > 0 && failed.length === photos.length
      ? sharedFailure(
          failed.flatMap(({ state }) => (state.kind === "failed" ? [state.failure] : [])),
        )
      : null);
  const retakeLabel = camera ? "다시 찍기" : "다른 사진 고르기";
  const noun = pickPages ? "쪽" : "사진";
  const source = pickPages ? "PDF" : "사진";

  if (hidden) return null;
  if (!shown) {
    const done = batch.filter((photo) => photo.state.kind === "read").length;
    const label = reading
      ? `${source} 읽는 중 ${String(done)}/${String(batch.length)}`
      : failure
        ? `${pickPages ? "PDF를" : "사진을"} 읽지 못했어요`
        : `카드 ${String(cardCount)}장 확인하기`;
    return (
      <ImportBar
        label={label}
        progress={reading && batch.length ? done / batch.length : null}
        open={open}
      />
    );
  }

  const viewedPhoto = read.find((photo) => photo.id === viewed);
  const viewerFoot = viewedPhoto && !(reading && !showing) && (
    <RereadOffer
      reread={reread}
      photo={viewedPhoto}
      disabled={working || pending}
      press={() => {
        setViewed(null);
        reread.reread(viewedPhoto);
      }}
    />
  );
  const viewer = viewed !== null && photos.some((photo) => photo.id === viewed) && (
    <PhotoViewer
      urls={photos.map((photo) => photo.url)}
      at={photos.findIndex((photo) => photo.id === viewed)}
      page={photos.find((photo) => photo.id === viewed)?.page}
      turn={(at) => {
        setViewed(photos[at]?.id ?? null);
      }}
      foot={viewerFoot}
      close={() => {
        setViewed(null);
      }}
    />
  );

  if (failure) {
    // The best way first, which is the screen's one raised button, drawn last.
    const ways: { label: string; press: (() => void) | "pick" }[] = [
      ...(isRetryable(failure) && photos.length
        ? [{ label: "다시 시도", press: retryFailed }]
        : []),
      ...(isRetakeable(failure)
        ? [
            pickPages
              ? { label: pagesLabel, press: pickPages }
              : { label: retakeLabel, press: "pick" as const },
          ]
        : []),
      ...(["noCards", "limit", "unavailable"].includes(failure.kind)
        ? [
            {
              label: "직접 입력",
              press: () => {
                addInstead("manual");
              },
            },
          ]
        : []),
      ...(failure.kind === "unavailable"
        ? [
            {
              label: "엑셀·CSV 파일",
              press: () => {
                addInstead("file");
              },
            },
          ]
        : []),
    ];
    return (
      <>
        <NoCardsView
          failure={failure}
          ofPdf={pickPages !== null}
          uncounted={uncounted}
          unread={
            photos.length === 1 && !pickPages ? "이 사진을 읽지 못했어요" : describeUnread(photos)
          }
          photo={photos[0]}
          openPhoto={setViewed}
          close={close}
          actions={
            ways.length > 0 &&
            ways
              .map(({ label, press }, at) =>
                press === "pick" ? (
                  <PhotoPicker
                    key={label}
                    label={label}
                    camera={camera}
                    multiple={!camera}
                    look={at === 0 ? ["primary", "cta"] : ["flat", "flat"]}
                    pick={retake}
                  />
                ) : (
                  <button
                    key={label}
                    type="button"
                    onClick={press}
                    className={
                      at === 0 ? buttonClass("primary", "cta") : buttonClass("flat", "flat")
                    }
                  >
                    {label}
                  </button>
                ),
              )
              .reverse()
          }
        />
        {viewer}
      </>
    );
  }

  if (!read.length || (reading && !showing))
    return (
      <>
        <MakingView
          photos={batch}
          several={photos.length > 1}
          note={note}
          cards={found}
          showCards={showCards}
          cancel={read.length && !stopSending ? null : cancel}
          openPhoto={setViewed}
          close={hide}
        />
        {viewer}
      </>
    );

  const large = read.find((photo) => photo.id === beside) ?? read[0];
  const several = read.length > 1;
  // While its cards are being changed or saved the list waits too.
  const held = refinement.refining !== null || reread.rereading || pending;
  const told: Told | null = reading
    ? null
    : reread.rereading || reread.failure
      ? tellReread(reread, noun)
      : (tellRefinement(refinement) ?? tellReread(reread, noun));
  const readCount = batch.filter((photo) => photo.state.kind === "read").length;
  const makeMore = () => {
    const [only, ...others] = refinablePhotos;
    if (only && !others.length) refinement.makeMore(only);
    else setChoosingMore(true);
  };
  const edited = editing && cardsOf(editing.card, formOf(editing.section))[0];
  const applyEdit = (card: Candidate) => {
    changeCandidate(card);
    setEditing(null);
  };
  const leaveOut =
    editing && included(editing.card, editing.section)
      ? () => {
          applyEdit({ ...editing.card, selected: false });
        }
      : undefined;
  return (
    <MakingScreen
      title={
        told?.title ??
        (reading ? `지금까지 카드 ${String(found)}장` : `카드 ${String(found)}장을 만들었어요`)
      }
      notes={told?.notes ?? []}
      lines={
        <>
          <div className="flex flex-wrap items-center justify-between gap-x-3">
            <button
              type="button"
              aria-haspopup="dialog"
              disabled={pending}
              onClick={() => {
                setChoosing(true);
              }}
              className="pressable -mx-1 flex min-h-tap-target max-w-full items-center gap-1 rounded-field px-1 text-left text-note text-ink-2 outline-ink focus-visible:outline-2"
            >
              <span className="min-w-0 wrap-anywhere">
                {target === "new" ? "새 노트에 추가돼요" : `${deck.name} 노트에 추가돼요`}
              </span>
              <AppIcon name="chevron-down" className="size-4" />
            </button>
            {told && <ToldAction told={told} disabled={pending} />}
          </div>
          {!reading && refinablePhotos.length > 0 && (
            <RefineRow
              refinement={refinement}
              held={held}
              cards={refinable.length > 0}
              ask={(kind) => {
                refinement.refine({ kind }, refinable);
              }}
              more={read.some((photo) => photo.readShort) ? null : makeMore}
              inWords={() => {
                setAsking(true);
              }}
            />
          )}
        </>
      }
      bar={
        <>
          <button
            type="button"
            onClick={() => {
              setViewed(large?.id ?? null);
            }}
            className="pressable flex min-h-tap-target items-center gap-2 rounded-field px-2 text-note font-semibold outline-ink focus-visible:outline-2 lg:hidden"
          >
            <AppIcon name="photo" className="size-small-icon" oneColour />
            <span className="max-[15rem]:sr-only">원본 {source}</span>
          </button>
          <SectionMenu
            noun={source}
            disabled={pending}
            sections={groups.flatMap((group) =>
              group.sections.map((section) => ({
                id: section.id,
                title: [
                  ...(several ? [nameOf(group.photo, photos.indexOf(group.photo))] : []),
                  ...(!several || group.sections.length > 1 ? [topicOf(section)] : []),
                ].join(", "),
                form: formOf(section),
                pronunciations: section.cards.some((card) => card.pronunciation !== null),
                extras: section.cards.some((card) => card.extras.length > 0),
                swappable: section.cards.some((card) => !card.cells && !isWhole(card)),
                anyIncluded: section.cards.some((card) => included(card, section)),
                change: (form) => {
                  changeForm(section, form);
                },
                toggle: () => {
                  toggleSection(section);
                },
              })),
            )}
            retake={
              photos.length === 1 && !reading
                ? {
                    label: pickPages ? pagesLabel : retakeLabel,
                    pick: () => {
                      discardThen(pickPages ?? (() => retakeInput.current?.click()));
                    },
                  }
                : undefined
            }
            report={
              made.length
                ? () => {
                    setReporting(true);
                  }
                : undefined
            }
          />
        </>
      }
      beside={
        large && (
          <>
            <LargePhoto
              url={large.url}
              label={`${nameOf(large, photos.indexOf(large))} 크게 보기`}
              open={() => {
                setViewed(large.id);
              }}
            />
            {several && <PhotoStrip photos={read} shown={large.id} show={setBeside} />}
            {large.unread.length === 0 && (
              <RereadOffer
                reread={reread}
                photo={large}
                disabled={working || pending}
                beside
                press={() => {
                  reread.reread(large);
                }}
              />
            )}
          </>
        )
      }
      actions={
        <div className="px-gutter lg:px-0">
          {reading && <ReadingBar label={describeProgress(batch, readCount)} stop={stopSending} />}
          <button
            type="button"
            disabled={pending || working || toSave.length === 0}
            onClick={add}
            className={`${buttonClass("primary", "cta")} w-full`}
          >
            {pending ? "저장 중" : `카드 ${String(cardCount)}장 추가`}
          </button>
          <p role="status" className="text-center text-note break-keep text-ink-2 not-empty:pt-3">
            {reported}
          </p>
          {message && !naming && (
            <p role="alert" className="pt-3 text-note break-keep text-dont-know-text">
              {message}
            </p>
          )}
        </div>
      }
      close={reading ? hide : leave}
      held={pending}
    >
      <input
        ref={retakeInput}
        type="file"
        accept="image/*"
        capture={camera ? "environment" : undefined}
        tabIndex={-1}
        aria-hidden
        onChange={(event) => {
          const chosen = Array.from(event.currentTarget.files ?? []);
          event.currentTarget.value = "";
          if (chosen.length) retake(chosen);
        }}
        className="sr-only"
      />
      <div inert={held} className={held ? "opacity-50" : ""}>
        <MadeList
          groups={groups}
          photos={photos}
          reread={reread.last}
          failed={failed}
          uncounted={uncounted}
          retryFailed={retryFailed}
          dropFailed={() => {
            remove((photo) => photo.state.kind !== "failed");
          }}
          formOf={formOf}
          collapsed={collapsed}
          toggleGroup={toggleGroup}
          included={included}
          inDeck={inDeck}
          changed={({ id }) =>
            !!refinement.refined &&
            (refinement.refined.changed.has(id) || refinement.refined.added.has(id))
          }
          include={(card) => {
            changeCandidate({ ...card, selected: true });
          }}
          edit={(card, section) => {
            setEditing({ card, section });
          }}
          openPhoto={setViewed}
          placeNote={(photo) => {
            if (reread.isAlready(photo)) return describeAlready(photo);
            return !reread.can(photo) && reread.isMonthUsed(photo)
              ? describeMonthUsed()
              : undefined;
          }}
          placeActions={(photo, place) => [
            ...(reread.can(photo)
              ? [
                  {
                    label: "다시 읽기",
                    disabled: working || pending,
                    press: () => {
                      reread.reread(photo);
                    },
                  },
                ]
              : []),
            ...(refinement.canRefine(photo) && !refinement.usedUp
              ? [
                  {
                    label: "직접 적기",
                    disabled: working || pending,
                    press: () => {
                      setWriting({ photo, place });
                    },
                  },
                ]
              : []),
          ]}
        />
        {!reading && !pickPages && photos.length < maxPhotos && (
          <div className="flex pt-3">
            <PhotoPicker
              label="사진 더 추가"
              icon
              camera={false}
              multiple
              look={["flat", "flat"]}
              disabled={pending || working}
              pick={(chosen) => {
                reread.forget();
                void addBatch(chosen);
              }}
            />
          </div>
        )}
      </div>
      {viewer}
      {asking && (
        <WordsSheet
          title="직접 요청"
          body="카드에서 바꾸고 싶은 점을 적어 주세요"
          label="바꾸고 싶은 점"
          hint="예: 영어 용어도 같이 써 줘"
          action="카드 바꾸기"
          maxLength={maxAskChars}
          draft={asked}
          keep={setAsked}
          done={(text) => {
            setAsking(false);
            refinement.refine({ kind: "text", text }, refinable);
          }}
          close={() => {
            setAsking(false);
          }}
        />
      )}
      {writing && (
        <WordsSheet
          title="못 읽은 글씨"
          body="적은 내용으로 카드를 더 만들어요"
          label={`${source}에 적힌 내용`}
          action="카드 만들기"
          maxLength={maxMaterialChars}
          draft={written.get(writing.place) ?? ""}
          keep={(draft) => {
            setWritten(new Map(written).set(writing.place, draft));
          }}
          picture={
            <PlacePhoto
              url={writing.photo.url}
              place={writing.place}
              label={`${nameOf(
                writing.photo,
                photos.findIndex(({ id }) => id === writing.photo.id),
              )} 크게 보기`}
              className="h-37.5 w-full"
              open={() => {
                setViewed(writing.photo.id);
              }}
            />
          }
          done={(text) => {
            setWriting(null);
            refinement.makeMore(writing.photo, { place: writing.place, text });
          }}
          close={() => {
            setWriting(null);
          }}
        />
      )}
      {choosingMore && (
        <Sheet
          title={`카드를 더 만들 ${noun}`}
          close={() => {
            setChoosingMore(false);
          }}
        >
          <ul className="divide-y divide-hairline overflow-hidden rounded-group bg-surface">
            {refinablePhotos.map((photo) => (
              <li key={photo.id}>
                <button
                  type="button"
                  onClick={() => {
                    setChoosingMore(false);
                    refinement.makeMore(photo);
                  }}
                  className="pressable min-h-button w-full px-4 py-3 text-left text-body"
                >
                  {nameOf(photo, photos.indexOf(photo))}
                </button>
              </li>
            ))}
          </ul>
        </Sheet>
      )}
      {choosing && (
        <TargetSheet
          deck={deck}
          target={target}
          created={created}
          choose={(next) => {
            chooseTarget(next);
            setChoosing(false);
          }}
          close={() => {
            setChoosing(false);
          }}
        />
      )}
      {reporting && (
        <CardReport
          cards={made}
          send={sendReport}
          close={() => {
            setReporting(false);
          }}
        />
      )}
      {naming && (
        <NewTargetSheet
          name={name}
          rename={setName}
          message={message}
          pending={pending}
          create={save}
          close={() => {
            if (!busy.current) setNaming(false);
          }}
        />
      )}
      {editing &&
        edited &&
        (editing.card.cells || isWhole(editing.card) ? (
          <MadeCardEditor
            blocks={edited.blocks}
            done={(cells) => {
              applyEdit({
                ...editing.card,
                cells,
                selected: included(editing.card, editing.section),
              });
            }}
            leaveOut={leaveOut}
            close={() => {
              setEditing(null);
            }}
          />
        ) : (
          <CardEditSheet
            // An edit keeps the card as it was, so an edited duplicate is not left out.
            card={{
              ...structuredClone(editing.card),
              selected: included(editing.card, editing.section),
            }}
            done={applyEdit}
            leaveOut={leaveOut}
            close={() => {
              setEditing(null);
            }}
          />
        ))}
      {discarding && (
        <Confirm
          title="찾은 카드를 버릴까요?"
          consequence={`찾은 카드 ${String(found)}장이 사라져요. 다시 읽으면 ${pickPages ? "" : `${period ? periodWords[period] : ""}사진 `}한도가 다시 쓰여요.`}
          confirmLabel="버리기"
          destructive
          onConfirm={() => {
            setDiscarding(null);
            discarding();
          }}
          close={() => {
            setDiscarding(null);
          }}
        />
      )}
    </MakingScreen>
  );
}
