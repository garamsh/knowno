import { vi } from "vitest";
import { forwardRefinement, streamPhoto } from "@/features/decks";

/** The bytes a JPEG begins with. */
export const jpegBytes = [255, 216, 255, 0];

/**
 * Whether [value] holds the members `preparePhoto` uses of a 2D context. jsdom has no 2D context,
 * so the stub holds only those members; this check is what lets it stand for one.
 */
function isDrawingContext(value: unknown): value is CanvasRenderingContext2D {
  return (
    typeof value === "object" &&
    value !== null &&
    "fillStyle" in value &&
    "fillRect" in value &&
    typeof value.fillRect === "function" &&
    "drawImage" in value &&
    typeof value.drawImage === "function"
  );
}

/**
 * jsdom decodes and draws nothing: the browser's decoder and canvas, as far as preparation uses
 * them. The byte after a photo's JPEG ones counts the photos prepared, from 1.
 */
export function stubBrowserImages({
  width = 1200,
  height = 900,
  decodes = true,
  sizes = [] as number[],
} = {}) {
  const drawn: { width: number; height: number }[] = [];
  const qualities: number[] = [];
  vi.stubGlobal(
    "createImageBitmap",
    vi.fn((_: Blob, options?: ImageBitmapOptions) =>
      decodes
        ? Promise.resolve({ width, height, close: vi.fn(), options })
        : Promise.reject(new DOMException("unsupported", "InvalidStateError")),
    ),
  );
  vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockImplementation(function (
    this: HTMLCanvasElement,
  ) {
    const context: unknown = {
      fillStyle: "",
      fillRect: vi.fn(),
      translate: vi.fn(),
      rotate: vi.fn(),
      drawImage: () => {
        drawn.push({ width: this.width, height: this.height });
      },
    };
    if (!isDrawingContext(context)) throw new Error("the stub lacks what preparePhoto draws with");
    return context;
  });
  vi.spyOn(HTMLCanvasElement.prototype, "toDataURL").mockImplementation(
    (type?: string, quality?: unknown) => {
      qualities.push(typeof quality === "number" ? quality : 1);
      const bytes = new Uint8Array(sizes[qualities.length - 1] ?? 1000);
      bytes.set([...jpegBytes, qualities.length]);
      return `data:${type ?? ""};base64,${Buffer.from(bytes).toString("base64")}`;
    },
  );
  return { drawn, qualities };
}

/** Which photo of a test the [image] sent for it is, in the order they were prepared, from 1. */
export function photoNumber(image: unknown): number | undefined {
  return typeof image === "string" ? Buffer.from(image, "base64")[jpegBytes.length] : undefined;
}

/** The bytes of jsdom's [blob], which Node's own fetch cannot read. */
function bytesOf(blob: Blob): Promise<Uint8Array<ArrayBuffer>> {
  const { promise, resolve } = Promise.withResolvers<Uint8Array<ArrayBuffer>>();
  const reader = new FileReader();
  reader.onload = () => {
    const url = typeof reader.result === "string" ? reader.result : "";
    resolve(Uint8Array.from(Buffer.from(url.replace(/^[^,]*,/u, ""), "base64")));
  };
  reader.readAsDataURL(blob);
  return promise;
}

/**
 * Serves the page's requests to `/api/photo-cards` and under it with their Route Handlers, as the
 * browser would send them from this site; every other request goes on as before. Returns whether
 * each request to them, in turn, is given up by the page.
 */
export function servePhotoCards(): { givenUp: boolean[] } {
  const signals: (AbortSignal | null | undefined)[] = [];
  const onward = globalThis.fetch;
  vi.stubGlobal("fetch", async (input: RequestInfo | URL, init?: RequestInit) => {
    if (typeof input !== "string" || !input.startsWith("/api/photo-cards"))
      return onward(input, init);
    signals.push(init?.signal);
    const body = init?.body instanceof Blob ? await bytesOf(init.body) : init?.body;
    const request = new Request(new URL(input, "https://knowno.test"), {
      ...init,
      body,
      headers: {
        ...Object.fromEntries(new Headers(init?.headers)),
        "Sec-Fetch-Site": "same-origin",
      },
    });
    return input.startsWith("/api/photo-cards/refine")
      ? forwardRefinement(request)
      : streamPhoto(request);
  });
  return {
    get givenUp() {
      return signals.map((signal) => signal?.aborted ?? false);
    },
  };
}
