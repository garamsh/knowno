// @vitest-environment node
import { describe, expect, it, vi } from "vitest";

import { metadata as privacy } from "../(legal)/privacy/page";
import { metadata as terms } from "../(legal)/terms/page";
import { metadata as intro } from "../intro/page";
import { metadata as root } from "../layout";
import robots from "../robots";
import sitemap from "../sitemap";

// The font loader runs only under Next's compiler.
vi.mock("next/font/local", () => ({ default: () => ({ variable: "" }) }));

describe("what a search engine is told", () => {
  it("may read every page, and finds the sitemap", () => {
    expect(robots()).toEqual({
      rules: { userAgent: "*", allow: "/" },
      sitemap: "https://knowno.app/sitemap.xml",
    });
  });

  it("is told to list no page that does not say otherwise", () => {
    expect(root.robots).toEqual({ index: false });
    expect(String(root.metadataBase)).toBe("https://knowno.app/");
  });

  it("is told to list the intro and the legal pages, each at its one address", () => {
    for (const [page, path] of [
      [intro, "/"],
      [terms, "/terms"],
      [privacy, "/privacy"],
    ] as const) {
      expect(page.robots).toEqual({ index: true, follow: true });
      expect(page.alternates).toEqual({ canonical: path });
    }
  });

  it("finds in the sitemap exactly the pages it may list", () => {
    expect(sitemap().map(({ url }) => url)).toEqual([
      "https://knowno.app/",
      "https://knowno.app/terms",
      "https://knowno.app/privacy",
    ]);
  });
});
