// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import {
  autoCoverKey,
  chosenCoverKey,
  coverLine,
  coverOf,
  coverOfCards,
  coverOfName,
} from "../cover";

// The shared cases of supabase/fixtures/cover/, which app/test/deck/cover_test.dart reads too, so
// that a note holds the same cover on the phone and the web.
const read = (name: string): unknown =>
  JSON.parse(
    readFileSync(
      path.join(import.meta.dirname, "../../../../../supabase/fixtures/cover", name),
      "utf8",
    ),
  );

/** A name, the cover its subject has, or null for none, and the cover the words choose. */
type Named = [name: string, subject: string | null, cover: string | null];
const names = read("names.json") as { ours: Named[]; invented: Named[] };

describe("the cover a name says", () => {
  it("is another subject's for fewer than 2 names in 100, of the notes we publish and invented ones", () => {
    const all = [...names.ours, ...names.invented];
    expect(all.length).toBeGreaterThan(600);
    const wrong = all.filter(([name, subject]) => {
      const cover = coverOfName(name);
      return cover !== null && cover !== subject;
    });
    expect(wrong.length / all.length).toBeLessThan(0.02);
    expect(all.map(([name]) => [name, coverOfName(name)])).toEqual(
      all.map(([name, , cover]) => [name, cover]),
    );
  });

  it("is a different one for each of the ten notes we publish", () => {
    const covers = names.ours.map(([name]) => coverOfName(name));
    expect(covers).toEqual(names.ours.map(([, subject]) => subject));
    expect(new Set(covers).size).toBe(10);
  });
});

describe("the cover of a note", () => {
  it.each(
    read("choice.json") as {
      case: string;
      id: string;
      name: string;
      icon?: string;
      subject?: string;
      cover: string;
    }[],
  )("$case: $cover", ({ cover, ...note }) => {
    expect(coverOf(note)).toBe(cover);
  });

  it("is the one stored under its key, over the name for the owner's and under it for the cards'", () => {
    const note = { id: "00000000-0000-4000-8000-000000000001", name: "한국사" };
    expect(coverOf({ ...note, icon: chosenCoverKey("snail") })).toBe("snail");
    expect(coverOf({ ...note, icon: autoCoverKey("teapot") })).toBe("comb-pot");
    expect(coverOf({ ...note, name: "3단원", icon: autoCoverKey("teapot") })).toBe("teapot");
  });

  it.each(
    read("cards.json") as {
      name: string;
      cards: { front: string; back: string }[];
      cover: string | null;
    }[],
  )("by its cards: $name", ({ cards, cover }) => {
    expect(coverOfCards(cards)).toBe(cover);
  });
});

describe("a cover's line", () => {
  it("moves right as more is painted, from left of the whole drawing to right of it", () => {
    const at = [0, 0.08, 0.5, 0.92, 1].map((share) =>
      Number.parseFloat(coverLine("comb-pot", share)),
    );
    expect(at).toEqual([...at].sort((a, b) => a - b));
    expect(new Set(at).size).toBe(5);
    expect(coverLine("comb-pot", 2)).toBe(coverLine("comb-pot", 1));
    expect(coverLine("comb-pot", -1)).toBe(coverLine("comb-pot", 0));
  });
});
