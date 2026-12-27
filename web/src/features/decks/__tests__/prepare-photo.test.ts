import { afterEach, describe, expect, it, vi } from "vitest";
import { stubBrowserImages } from "@/testing/photos";
import { preparePhoto } from "../extract-photo";
import { describeFailure } from "../photo-failure";

vi.mock("next/headers", () => import("@/testing/next-headers"));
afterEach(() => {
  vi.unstubAllGlobals();
  vi.restoreAllMocks();
});

describe("photo preparation", () => {
  it("scales a large photo to 2048 px on its long side and asks the decoder for its EXIF orientation", async () => {
    const { drawn } = stubBrowserImages({ width: 4000, height: 3000 });
    const prepared = await preparePhoto(new File([new Uint8Array(8 * 1024 * 1024)], "big.jpg"));
    expect(prepared).toBeInstanceOf(File);
    expect(prepared).toHaveProperty("type", "image/jpeg");
    expect(drawn).toEqual([{ width: 2048, height: 1536 }]);
    expect(vi.mocked(createImageBitmap).mock.calls[0]?.[1]).toEqual({
      imageOrientation: "from-image",
    });
  });
  it("re-encodes a small PNG as JPEG at its own size, rather than sending it as it is", async () => {
    const { drawn } = stubBrowserImages({ width: 800, height: 600 });
    const png = new File([new Uint8Array([137, 80, 78, 71])], "small.png", { type: "image/png" });
    const prepared = await preparePhoto(png);
    expect(prepared).not.toBe(png);
    expect(prepared).toHaveProperty("type", "image/jpeg");
    expect(drawn).toEqual([{ width: 800, height: 600 }]);
  });
  it("lowers the quality until the photo is under the upload bound, and refuses one that never is", async () => {
    const over = 3 * 1024 * 1024 + 1;
    const fits = stubBrowserImages({ sizes: [over, over, 1000] });
    expect(await preparePhoto(new Blob())).toBeInstanceOf(File);
    expect(fits.qualities).toEqual([0.85, 0.7, 0.55]);
    vi.restoreAllMocks();
    stubBrowserImages({ sizes: [over, over, over, over] });
    expect(await preparePhoto(new Blob())).toEqual({ kind: "refused" });
  });
  it("names the formats to choose for a photo the browser cannot decode", async () => {
    stubBrowserImages({ decodes: false });
    const failure = await preparePhoto(new File([new Uint8Array(4)], "photo.heic"));
    expect(failure).toEqual({ kind: "unreadable" });
    if (!("kind" in failure)) throw new Error("decoded");
    expect(describeFailure(failure)).toBe(
      "이 사진을 읽을 수 없어요. JPEG, PNG, WebP 사진을 골라 주세요.",
    );
  });
});
