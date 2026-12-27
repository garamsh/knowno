// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { grassItems } from "../home-grass-drawings";
import {
  grownBy,
  meadowShare,
  type PlacedPlant,
  placeGrass,
  placeRidge,
  sizeAt,
} from "../home-grass-layout";
import type { Box } from "../home-scene-layout";

type Sides = [left: number, top: number, right: number, bottom: number];
type Case = {
  name: string;
  ground: [width: number, height: number];
  days: Sides | null;
  clear: Sides[];
  scale: number;
  /** Each plant as its place among the drawings, its root and 1 where it is mirrored. */
  ridge: [item: number, x: number, y: number, flip: number][];
  plants: [item: number, x: number, y: number, flip: number][];
};

const cases = JSON.parse(
  readFileSync(
    path.join(import.meta.dirname, "../../../../supabase/fixtures/home-scene/grass.json"),
    "utf8",
  ),
) as Case[];

const box = ([left, top, right, bottom]: Sides): Box => ({ left, top, right, bottom });

function match(placed: PlacedPlant[], expected: Case["plants"]) {
  expect(placed.map(({ item, flip }) => [item, Number(flip)])).toEqual(
    expected.map(([item, , , flip]) => [item, flip]),
  );
  placed.forEach(({ x, y }, i) => {
    expect(x).toBeCloseTo(expected[i]?.[1] ?? NaN, 0);
    expect(y).toBeCloseTo(expected[i]?.[2] ?? NaN, 0);
  });
}

describe("홈's grass", () => {
  // supabase/fixtures/home-scene/grass.json, which app/test/design/home_grass_test.dart reads too.
  it.each(cases)("is placed on $name", ({ ground: [width, height], days, clear, ...expected }) => {
    match(placeRidge(width), expected.ridge);
    const placed = placeGrass(width, height, days && box(days), clear.map(box));
    match(placed, expected.plants);
    for (const { item, scale } of placed) {
      expect(scale).toBeCloseTo(grassItems[item]?.group === "days" ? 1 : expected.scale, 3);
    }
  });

  it("grows by the square root of its days, full at 60, and has the meadow's colour before", () => {
    expect([0, 15, 60, 90].map(grownBy)).toEqual([0, 0.5, 1, 1]);
    expect([0, 0.4, 0.8, 1].map(meadowShare)).toEqual([0, 0.5, 1, 1]);
  });

  it("shows each plant from its own time on, whole 0.2 later", () => {
    const [item] = grassItems;
    if (!item) throw new Error("no plant");
    expect(sizeAt(item, item.at)).toBe(0);
    expect(sizeAt(item, item.at + 0.1)).toBeCloseTo(0.75);
    expect(sizeAt(item, 1)).toBe(1);
    expect(grassItems.filter((each) => sizeAt(each, 0) > 0)).toEqual([]);
    expect(grassItems.filter((each) => sizeAt(each, 1) < 1)).toEqual([]);
  });
});
