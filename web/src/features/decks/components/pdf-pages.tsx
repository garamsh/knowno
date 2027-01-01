"use client";

import { useEffect, useEffectEvent, useRef, useState } from "react";

import { AppIcon } from "@/design/app-icon";
import { buttonClass } from "@/design/button";
import { type OpenPdf, openPdf, type PdfRefusal } from "@/design/open-pdf";
import { maxLongSide } from "@/design/prepare-photo";
import { Sheet } from "@/design/sheet";
import { PlusLink } from "@/design/plus-link";
import { readAllowance } from "../actions";
import { useImportOwner } from "../hooks/use-import-owner";
import type { ChosenPhoto } from "../hooks/use-photo-reading";
import { type Allowance, describePages, roomIn } from "../photo-allowance";
import { MakingScreen } from "./making-screen";
import { PdfSource } from "./pdf-source";

const bytesPerMb = 1024 * 1024;
/** The long side, in pixels, a page is drawn at to be picked from. */
const smallSide = 400;

type Refusal = PdfRefusal | "tooLarge";

/**
 * "쪽 고르기": the pages of a PDF, the first [file] picked, to pick those cards are [make]d of. The
 * file is opened and its pages drawn in the browser, and nothing of it is sent from here. One that
 * does not open says why, with the way to another.
 */
export function PdfPages({
  file: first,
  owner,
  make,
  close,
}: {
  file: File;
  /** The user the PDF is of already, from cards made of it before; null for one just picked. */
  owner: string | null;
  /** Makes cards of the pages, [owner] the user they are of; null while nobody could say. */
  make: (photos: ChosenPhoto[], owner: string | null) => void;
  close: () => void;
}) {
  const [file, setFile] = useState(first);
  const [allowance, setAllowance] = useState<Allowance | null>(null);
  const [pdf, setPdf] = useState<OpenPdf | null>(null);
  const [refusal, setRefusal] = useState<Refusal | null>(null);
  const { hidden, claim, id: ownerId } = useImportOwner(close, owner);
  // The PDF is the user's who picked it, before a page is sent.
  const own = useEffectEvent(() => {
    void claim();
  });
  useEffect(() => {
    own();
  }, []);

  useEffect(() => {
    let current = true;
    let opened: OpenPdf | null = null;
    const isCurrent = () => current;
    async function open() {
      const allowed = await readAllowance().catch(() => null);
      if (!isCurrent()) return;
      setAllowance(allowed);
      // Without what a PDF may be, none is opened.
      if (!allowed?.pdf) setRefusal("unavailable");
      else if (file.size > allowed.pdf.maxMb * bytesPerMb) setRefusal("tooLarge");
      else {
        const result = await openPdf(file);
        if (typeof result !== "string") opened = result;
        // Closed while it opened.
        if (!isCurrent()) opened?.close();
        else if (typeof result === "string") setRefusal(result);
        else setPdf(result);
      }
    }
    void open();
    return () => {
      current = false;
      opened?.close();
    };
  }, [file]);

  if (hidden) return null;
  if (refusal) {
    const free = allowance?.kind === "limited" && allowance.free;
    const { title, body } = describeRefusal(refusal, file, allowance?.pdf?.maxMb ?? 0, free);
    return (
      <Sheet title={title} description={body} close={close}>
        <div className="flex flex-col gap-3 pt-5 pb-2">
          {refusal === "outdated" ? (
            <button
              type="button"
              onClick={() => {
                window.location.reload();
              }}
              className={`${buttonClass("primary", "cta")} w-full`}
            >
              새로 고침
            </button>
          ) : (
            <PdfSource
              className={`${buttonClass("primary", "cta")} w-full focus-within:outline-2 focus-within:outline-offset-2 focus-within:outline-ink`}
              pick={(next) => {
                setRefusal(null);
                setPdf(null);
                setFile(next);
              }}
            >
              다른 파일 고르기
            </PdfSource>
          )}
          {refusal === "tooLarge" && free && (
            <PlusLink close={close} className={buttonClass("flat", "flat")} />
          )}
        </div>
      </Sheet>
    );
  }
  return (
    <PagePicker
      file={file}
      pdf={pdf}
      allowance={allowance}
      make={(photos) => {
        make(photos, ownerId());
      }}
      close={close}
    />
  );
}

/** The pages of [pdf], which is null while [file] opens. */
function PagePicker({
  file,
  pdf,
  allowance,
  make,
  close,
}: {
  file: File;
  pdf: OpenPdf | null;
  allowance: Allowance | null;
  make: (photos: ChosenPhoto[]) => void;
  close: () => void;
}) {
  const [picked, setPicked] = useState<number[]>([]);
  // Which of the pages picked is being drawn to be sent; null until cards are asked for.
  const [drawing, setDrawing] = useState<number | null>(null);
  const [message, setMessage] = useState("");
  const left = useRef(false);
  useEffect(() => {
    left.current = false;
    return () => {
      left.current = true;
    };
  }, []);
  const small = useSmallPages(pdf);
  const room = roomIn(allowance, true);
  const free = allowance?.kind === "limited" && allowance.free;
  const count = String(picked.length);

  function toggle(page: number) {
    setMessage("");
    if (room === 1) setPicked([page]);
    else if (picked.includes(page)) setPicked(picked.filter((other) => other !== page));
    else setPicked([...picked, page].sort((a, b) => a - b));
  }
  /**
   * Draws the pages picked as they are sent, one after another. Where some cannot be, they are named
   * together and picked no more, and none is sent.
   */
  async function draw(from: OpenPdf) {
    setMessage("");
    const photos: ChosenPhoto[] = [];
    const not: number[] = [];
    for (const [at, page] of picked.entries()) {
      setDrawing(at + 1);
      const upload = await from.draw(page, maxLongSide);
      if (left.current) return;
      if (upload) photos.push({ file: upload, upload, page });
      else not.push(page);
    }
    if (not.length) {
      setDrawing(null);
      setPicked(picked.filter((page) => !not.includes(page)));
      setMessage(`${not.join(", ")}쪽은 열 수 없어요. 다른 쪽을 골라 주세요`);
      return;
    }
    make(photos);
  }
  const line = describePages(allowance);
  const full = room > 1 && picked.length >= room;
  return (
    <MakingScreen
      title="쪽 고르기"
      lines={
        <div className="mt-1 mb-4 text-note break-keep text-muted">
          <p aria-live="polite" className="wrap-anywhere">
            {pdf ? `${file.name}, ${String(pdf.pages)}쪽` : `${file.name} 여는 중`}
          </p>
          {line && <p>{line}</p>}
        </div>
      }
      close={close}
      actions={
        <div className="px-gutter lg:px-0">
          <p role="status" className="sr-only">
            {drawing !== null
              ? `준비하는 중 ${String(drawing)}/${count}`
              : full && `${count}쪽을 모두 골랐어요`}
          </p>
          <div aria-live="polite">
            {message && <p className="pb-3 text-note break-keep text-dont-know-text">{message}</p>}
          </div>
          {free && (
            <p className="flex flex-wrap items-center justify-center gap-x-3 text-note text-muted">
              여러 쪽은 플러스에서
              <PlusLink close={close} />
            </p>
          )}
          <button
            type="button"
            disabled={!pdf || picked.length === 0 || drawing !== null}
            onClick={() => {
              if (pdf) void draw(pdf);
            }}
            className={`${buttonClass("primary", "cta")} w-full`}
          >
            {drawing !== null
              ? `준비하는 중 ${String(drawing)}/${count}`
              : room > 1 && picked.length > 1
                ? `${count}쪽으로 카드 만들기`
                : "카드 만들기"}
          </button>
        </div>
      }
    >
      {pdf && (
        <ul
          role={room === 1 ? "radiogroup" : "group"}
          aria-label="카드를 만들 쪽"
          className="grid grid-cols-[repeat(auto-fill,minmax(5.5rem,1fr))] gap-3 px-0.5 pt-0.5 lg:grid-cols-5"
        >
          {Array.from({ length: pdf.pages }, (_, at) => at + 1).map((page) => {
            const url = small.urls.get(page);
            return (
              <li key={page} role="presentation" ref={small.watch} data-page={page}>
                <label className="pressable relative flex aspect-3/4 cursor-pointer flex-col justify-end overflow-hidden rounded-field bg-surface bg-cover bg-top p-2 outline-accent has-checked:outline-3 has-focus-visible:outline-3 has-focus-visible:outline-ink has-disabled:cursor-default has-disabled:opacity-40">
                  {url && (
                    <span
                      aria-hidden
                      className="absolute inset-0 bg-cover bg-top"
                      style={{ backgroundImage: `url(${url})` }}
                    />
                  )}
                  <input
                    type={room === 1 ? "radio" : "checkbox"}
                    name="page"
                    aria-label={`${String(page)}쪽`}
                    checked={picked.includes(page)}
                    disabled={drawing !== null || room === 0 || (full && !picked.includes(page))}
                    onChange={() => {
                      toggle(page);
                    }}
                    className="peer sr-only"
                  />
                  <span
                    aria-hidden
                    className="relative flex min-h-6 min-w-6 items-center justify-center self-start rounded-full bg-surface px-1.5 text-section text-ink-2"
                  >
                    {page}
                  </span>
                  <span
                    aria-hidden
                    className="absolute right-2 bottom-2 flex size-6 items-center justify-center rounded-full border-2 border-ink-2 bg-surface text-transparent peer-checked:border-accent peer-checked:bg-accent peer-checked:text-on-primary"
                  >
                    <AppIcon name="check" className="size-4" />
                  </span>
                </label>
              </li>
            );
          })}
        </ul>
      )}
    </MakingScreen>
  );
}

/** The pages of [pdf] drawn small as each comes near the screen, one at a time, each once. */
function useSmallPages(pdf: OpenPdf | null) {
  const [urls, setUrls] = useState<ReadonlyMap<number, string>>(new Map());
  const made = useRef<string[]>([]);
  const near = useRef(new Set<number>());
  const asked = useRef(new Set<number>());
  const drawing = useRef(false);
  const items = useRef(new Set<Element>());
  const observer = useRef<IntersectionObserver | null>(null);

  const drawNear = useEffectEvent(async (from: OpenPdf, isCurrent: () => boolean) => {
    if (drawing.current) return;
    drawing.current = true;
    for (;;) {
      const next = [...near.current].sort((a, b) => a - b).find((at) => !asked.current.has(at));
      if (next === undefined) break;
      asked.current.add(next);
      const file = await from.draw(next, smallSide);
      if (!isCurrent()) break;
      if (!file) continue;
      const url = URL.createObjectURL(file);
      made.current.push(url);
      setUrls((current) => new Map(current).set(next, url));
    }
    drawing.current = false;
  });
  useEffect(() => {
    if (!pdf) return;
    let current = true;
    const watching = new IntersectionObserver(
      (entries) => {
        for (const { target, isIntersecting } of entries) {
          const page = Number(target instanceof HTMLElement ? target.dataset.page : NaN);
          if (isIntersecting) near.current.add(page);
          else near.current.delete(page);
        }
        void drawNear(pdf, () => current);
      },
      { rootMargin: "300px" },
    );
    observer.current = watching;
    for (const item of items.current) watching.observe(item);
    return () => {
      current = false;
      watching.disconnect();
    };
  }, [pdf]);
  useEffect(
    () => () => {
      for (const url of made.current) URL.revokeObjectURL(url);
    },
    [],
  );
  const [watch] = useState(() => (item: HTMLElement | null) => {
    if (!item) return;
    items.current.add(item);
    observer.current?.observe(item);
    return () => {
      items.current.delete(item);
      observer.current?.unobserve(item);
    };
  });
  return { urls, watch };
}

/** Why [file] is not shown, and what can be done, on a plan that opens [maxMb]. */
function describeRefusal(
  refusal: Refusal,
  file: File,
  maxMb: number,
  free: boolean,
): { title: string; body: string } {
  switch (refusal) {
    case "tooLarge":
      return {
        title: "파일이 너무 커요",
        body: `${String(Math.ceil(file.size / bytesPerMb))}MB예요. ${free ? "무료는 " : ""}${String(maxMb)}MB까지 열 수 있어요`,
      };
    case "locked":
      return { title: "비밀번호가 걸린 PDF예요", body: "비밀번호를 푼 파일로 골라 주세요" };
    case "broken":
      return { title: "파일을 열 수 없어요", body: "파일이 손상됐을 수 있어요" };
    case "unavailable":
      return { title: "파일을 열 수 없어요", body: "잠시 뒤에 다시 시도해 주세요" };
    case "outdated":
      return {
        title: "파일을 열 수 없어요",
        body: "페이지를 새로 고친 뒤 다시 골라 주세요",
      };
  }
}
