"use client";

import { createContext, type ReactNode, use, useState } from "react";
import type { Deck } from "../library";
import type { ChosenPhoto } from "../hooks/use-photo-reading";
import { PdfPages } from "./pdf-pages";
import { PhotoGathering } from "./photo-gathering";
import { PhotoImport } from "./photo-import";

/** Another way to add a note's cards, which an unavailable photo import offers in its place. */
export type AddInstead = (way: "manual" | "file") => void;

/** What was picked to make cards of: photos, or a PDF whose pages are then picked. */
export type Picked = { files: File[]; camera: boolean } | { pdf: File };

/**
 * The tab's one photo import: the deck it adds to, what was picked for it, and the photos it reads
 * once the user has gathered them or picked the pages.
 */
type Job = {
  id: number;
  deck: Deck;
  picked: Picked;
  chosen?: ChosenPhoto[];
  /** The user it is of; null until the server has said. */
  owner: string | null;
  addInstead: AddInstead;
};

type PhotoImportsValue = {
  /**
   * Shows what was [picked] to gather photos or pages from, which are then read into [deck], or,
   * while an import is under way, shows that one and takes nothing new.
   */
  start: (deck: Deck, picked: Picked, addInstead: AddInstead) => void;
  /** Shows the import under way; null while there is none. */
  open: (() => void) | null;
};

const PhotoImportsContext = createContext<PhotoImportsValue | null>(null);

/**
 * The tab's photo import, which belongs to the tab rather than to a page: it reads on while the
 * user goes to any page, study included, and its bar heads every page while its screen is closed
 * (ADR 0183). Reloading or closing the tab ends it, and so does signing out or in as another user
 * (`use-import-owner.ts`).
 */
export function PhotoImports({ children }: { children: ReactNode }) {
  const [job, setJob] = useState<Job | null>(null);
  const [shown, setShown] = useState(false);
  const [next, setNext] = useState(0);
  function end() {
    setJob(null);
    setShown(false);
  }
  const value: PhotoImportsValue = {
    start(deck, picked, addInstead) {
      if (!job) {
        setJob({ id: next, deck, picked, owner: null, addInstead });
        setNext(next + 1);
      }
      setShown(true);
    },
    open: job
      ? () => {
          setShown(true);
        }
      : null,
  };
  return (
    <PhotoImportsContext value={value}>
      {job && !job.chosen && "files" in job.picked && (
        <PhotoGathering
          key={`gathering ${String(job.id)}`}
          files={job.picked.files}
          make={(chosen, owner) => {
            setJob({ ...job, chosen, owner });
          }}
          close={end}
        />
      )}
      {job && !job.chosen && "pdf" in job.picked && (
        <PdfPages
          key={`pages ${String(job.id)}`}
          file={job.picked.pdf}
          owner={job.owner}
          make={(chosen, owner) => {
            setJob({ ...job, chosen, owner });
          }}
          close={end}
        />
      )}
      {job?.chosen && (
        <PhotoImport
          key={job.id}
          deck={job.deck}
          camera={"camera" in job.picked && job.picked.camera}
          chosen={job.chosen}
          firstOwner={job.owner}
          shown={shown}
          open={() => {
            setShown(true);
          }}
          hide={() => {
            setShown(false);
          }}
          close={end}
          pickPages={
            "pdf" in job.picked
              ? () => {
                  setJob({ ...job, id: next, chosen: undefined });
                  setNext(next + 1);
                }
              : null
          }
          addInstead={(way) => {
            end();
            job.addInstead(way);
          }}
        />
      )}
      {children}
    </PhotoImportsContext>
  );
}

/** The tab's photo import, which [PhotoImports] holds. */
export function usePhotoImports(): PhotoImportsValue {
  const value = use(PhotoImportsContext);
  if (!value) throw new Error("usePhotoImports is called outside PhotoImports");
  return value;
}
