import { encodeUpload, releaseCanvas } from "./prepare-photo";

/** A PDF open in the browser. */
export type OpenPdf = {
  /** How many pages it has. */
  pages: number;
  /**
   * Page [number], from 1, as a JPEG [longSide] pixels long; null where it cannot be drawn. Pages
   * are drawn one at a time, in the order asked for.
   */
  draw: (number: number, longSide: number) => Promise<File | null>;
  /** Lets go of the file and its worker. */
  close: () => void;
};

/**
 * Why a PDF did not open: it asks for a password, is damaged, its reader could not be loaded, or the
 * reader this page would load is no longer served, as once a new version of the web is deployed.
 */
export type PdfRefusal = "locked" | "broken" | "unavailable" | "outdated";

/**
 * Opens [file] in the browser with PDF.js, loaded as the first is opened; nothing of it is sent.
 * Its build for older browsers is used, since the other needs ones of this year. What it reads by
 * address is this site's own and of its own version, under `/pdfjs/` (next.config.ts).
 */
export async function openPdf(file: Blob): Promise<OpenPdf | PdfRefusal> {
  let pdfjs: typeof import("pdfjs-dist/legacy/build/pdf.mjs");
  let data: Uint8Array;
  try {
    pdfjs = await import("pdfjs-dist/legacy/build/pdf.mjs");
  } catch {
    return navigator.onLine ? "outdated" : "unavailable";
  }
  try {
    data = new Uint8Array(await file.arrayBuffer());
  } catch {
    return "unavailable";
  }
  const { version } = pdfjs;
  const served = (path: string) => new URL(`/pdfjs/${version}/${path}`, window.location.href).href;
  pdfjs.GlobalWorkerOptions.workerSrc = served("pdf.worker.min.mjs");
  const opening = pdfjs.getDocument({
    data,
    cMapUrl: served("cmaps/"),
    standardFontDataUrl: served("standard_fonts/"),
    wasmUrl: served("wasm/"),
    iccUrl: served("iccs/"),
  });
  try {
    const pdf = await opening.promise;
    if (pdf.numPages === 0) {
      void opening.destroy();
      return "broken";
    }
    let last: Promise<unknown> = Promise.resolve();
    return {
      pages: pdf.numPages,
      draw: (number, longSide) => {
        const drawn = last.then(async () => {
          const canvas = document.createElement("canvas");
          try {
            const page = await pdf.getPage(number);
            const whole = page.getViewport({ scale: 1 });
            const viewport = page.getViewport({
              scale: longSide / Math.max(whole.width, whole.height),
            });
            canvas.width = Math.max(1, Math.round(viewport.width));
            canvas.height = Math.max(1, Math.round(viewport.height));
            await page.render({ canvas, viewport }).promise;
            page.cleanup();
            return encodeUpload(canvas);
          } catch {
            return null;
          } finally {
            releaseCanvas(canvas);
          }
        });
        last = drawn;
        return drawn;
      },
      close: () => {
        void opening.destroy();
      },
    };
  } catch (cause) {
    void opening.destroy();
    if (cause instanceof pdfjs.PasswordException) return "locked";
    if (cause instanceof pdfjs.InvalidPDFException) return "broken";
    return (await isGone(pdfjs.GlobalWorkerOptions.workerSrc)) ? "outdated" : "unavailable";
  }
}

/** Whether the server says it has nothing at [address]. */
async function isGone(address: string): Promise<boolean> {
  try {
    return (await fetch(address, { method: "HEAD" })).status === 404;
  } catch {
    return false;
  }
}
