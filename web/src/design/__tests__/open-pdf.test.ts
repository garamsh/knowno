import { http, HttpResponse } from "msw";
import { afterEach, describe, expect, it, vi } from "vitest";
import { server } from "@/testing/mocks/server";
import { openPdf } from "../open-pdf";

const pdfjs = vi.hoisted(() => ({
  getDocument: vi.fn(),
  PasswordException: class extends Error {},
  InvalidPDFException: class extends Error {},
}));
// jsdom runs no worker, so what PDF.js answers of a file is substituted.
vi.mock("pdfjs-dist/legacy/build/pdf.mjs", () => ({
  version: "1.2.3",
  GlobalWorkerOptions: { workerSrc: "" },
  ...pdfjs,
}));

const worker = `${window.location.origin}/pdfjs/1.2.3/pdf.worker.min.mjs`;
const destroy = vi.fn();
const answers = (promise: () => Promise<unknown>) => {
  pdfjs.getDocument.mockImplementationOnce(() => ({ promise: promise(), destroy }));
};
const open = () => openPdf(new File(["%PDF"], "a.pdf"));
afterEach(() => {
  destroy.mockClear();
});

describe("openPdf", () => {
  it.each([
    ["locked", new pdfjs.PasswordException()],
    ["broken", new pdfjs.InvalidPDFException()],
  ])("tells a file is %s, asking the server for nothing", async (refusal, cause) => {
    answers(() => Promise.reject(cause));
    expect(await open()).toBe(refusal);
    expect(destroy).toHaveBeenCalledOnce();
  });
  it.each([
    ["outdated", "is served no more", () => new HttpResponse(null, { status: 404 })],
    ["unavailable", "is still served", () => new HttpResponse(null)],
    ["unavailable", "cannot be asked for", () => HttpResponse.error()],
  ])("says %s where the worker of its version %s", async (refusal, _, answer) => {
    server.use(http.head(worker, answer));
    answers(() => Promise.reject(new Error("Setting up fake worker failed")));
    expect(await open()).toBe(refusal);
  });
  it("takes a file of no pages for a damaged one", async () => {
    answers(() => Promise.resolve({ numPages: 0 }));
    expect(await open()).toBe("broken");
    expect(destroy).toHaveBeenCalledOnce();
  });
  it("counts the pages of one that opens, and lets go of it", async () => {
    answers(() => Promise.resolve({ numPages: 3 }));
    const pdf = await open();
    if (typeof pdf === "string") throw new Error(`refused as ${pdf}`);
    expect(pdf.pages).toBe(3);
    pdf.close();
    expect(destroy).toHaveBeenCalledOnce();
  });
});
