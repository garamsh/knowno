import { createHash } from "node:crypto";

import { afterEach, describe, expect, it, vi } from "vitest";

import { prepareImage } from "../prepare-image";

const encoded = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 7, 7, 7]);

/**
 * Whether [value] holds the members `prepareImage` uses of a 2D context. jsdom has no 2D context,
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
 * jsdom decodes and draws nothing: the browser's decoder and canvas, as far as the crop uses
 * them, recording where each is drawn, its canvas size and each encoding's quality.
 */
function stubBrowserImages({
  width,
  height,
  decodes = true,
}: {
  width: number;
  height: number;
  decodes?: boolean;
}) {
  const drawn: { at: number[]; canvas: [number, number] }[] = [];
  const encodings: { type?: string; quality?: number }[] = [];
  vi.stubGlobal(
    "createImageBitmap",
    vi.fn(() =>
      decodes
        ? Promise.resolve({ width, height, close: vi.fn() })
        : Promise.reject(new DOMException("unsupported", "InvalidStateError")),
    ),
  );
  vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockImplementation(function (
    this: HTMLCanvasElement,
  ) {
    const context: unknown = {
      fillStyle: "",
      fillRect: vi.fn(),
      drawImage: (_: unknown, ...at: number[]) => {
        drawn.push({ at, canvas: [this.width, this.height] });
      },
    };
    if (!isDrawingContext(context)) throw new Error("the stub lacks what prepareImage draws with");
    return context;
  });
  vi.spyOn(HTMLCanvasElement.prototype, "toDataURL").mockImplementation(
    (type?: string, quality?: unknown) => {
      encodings.push({ type, quality: typeof quality === "number" ? quality : undefined });
      return `data:${type ?? ""};base64,${Buffer.from(encoded).toString("base64")}`;
    },
  );
  return { drawn, encodings };
}
afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe("a photo, prepared as the phone's cropImage", () => {
  it("keeps a wide photo whole at its aspect ratio, scaled to 1024 px on its longer side, with its size", async () => {
    const { drawn, encodings } = stubBrowserImages({ width: 4000, height: 3000 });
    const prepared = await prepareImage(new Blob([new Uint8Array(10)]));

    expect(drawn).toEqual([{ at: [0, 0, 1024, 768], canvas: [1024, 768] }]);
    expect(encodings).toEqual([{ type: "image/jpeg", quality: 0.85 }]);
    expect(prepared).toMatchObject({
      width: 1024,
      height: 768,
      sha256: createHash("sha256").update(encoded).digest("hex"),
    });
    expect(vi.mocked(createImageBitmap).mock.calls[0]?.[1]).toEqual({
      imageOrientation: "from-image",
    });
  });

  it("keeps a small tall photo whole at its own size rather than scaling it up", async () => {
    const { drawn } = stubBrowserImages({ width: 600, height: 900 });
    const prepared = await prepareImage(new Blob([new Uint8Array(10)]));
    expect(drawn).toEqual([{ at: [0, 0, 600, 900], canvas: [600, 900] }]);
    expect(prepared).toMatchObject({ width: 600, height: 900 });
  });

  it("gives nothing for a file the browser cannot decode, against one it can", async () => {
    stubBrowserImages({ width: 10, height: 10, decodes: false });
    expect(await prepareImage(new Blob([new Uint8Array(1)]))).toBeNull();
    vi.restoreAllMocks();
    stubBrowserImages({ width: 10, height: 10 });
    expect(await prepareImage(new Blob([new Uint8Array(1)]))).not.toBeNull();
  });
});
