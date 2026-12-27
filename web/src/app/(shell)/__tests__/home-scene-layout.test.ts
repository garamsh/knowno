// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { placeScene } from "../_components/home-scene-layout";

type Case = {
  name: string;
  sky: [number, number];
  clear: [number, number, number, number][];
  parts: { part: string; x: number; y: number; scale: number }[];
};

describe("홈's scene", () => {
  // supabase/fixtures/home-scene/layout.json, which app/test/home/home_scene_test.dart reads too.
  it.each(
    JSON.parse(
      readFileSync(
        path.join(import.meta.dirname, "../../../../../supabase/fixtures/home-scene/layout.json"),
        "utf8",
      ),
    ) as Case[],
  )("is placed on $name", ({ sky: [width, height], clear, parts }) => {
    const placed = placeScene(
      width,
      height,
      clear.map(([left, top, right, bottom]) => ({ left, top, right, bottom })),
    );
    expect(placed.map(({ part }) => part)).toEqual(parts.map(({ part }) => part));
    placed.forEach(({ x, y, scale }, i) => {
      expect(x).toBeCloseTo(parts[i]?.x ?? NaN, 1);
      expect(y).toBeCloseTo(parts[i]?.y ?? NaN, 1);
      expect(scale).toBeCloseTo(parts[i]?.scale ?? NaN, 2);
    });
  });
});
