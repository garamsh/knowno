import { sceneFoot, sceneParts } from "./home-scene-drawings";

/** A part of the scene, by its name in tools/brand/home-scene/scene.svg. */
export type ScenePart = keyof typeof sceneParts;

/** Where a part is drawn: a point p of the frame at (x, y) + p * scale. */
export type PlacedPart = { part: ScenePart; x: number; y: number; scale: number };

/** A box on the sky, from its top left. */
export type Box = { left: number; top: number; right: number; bottom: number };

/** How high the ground's crest rises above the sky's foot at its sides, the height of the hill. */
export const homeHill = 32;

/** How far below the ridge a tree stands. */
const sink = 2;

/** How far a cloud drifts to either side, as scene-drift in globals.css moves it. */
const drift = 10;

/** How far the ground rises above the sky's foot at [x] of a sky [width] wide: a quadratic curve. */
export const ridgeAt = (x: number, width: number) => 4 * homeHill * (x / width) * (1 - x / width);

const centre = (part: ScenePart) => (sceneParts[part].box[0] + sceneParts[part].box[2]) / 2;

/** Whether [part] drifts from side to side, as the clouds do. */
export const drifts = (part: ScenePart) => part.startsWith("cloud-");

/**
 * The scene's parts on a sky [width] by [height], back to front (ADR 0327).
 *
 * Each keeps to its own place instead of the frame stretching: the mountains at either foot, with
 * more far ones between them where the sky is wide, the trees on the ridge, the clouds at the sides
 * at their share of the height. All grow with a sky wider than a phone's, up to half as large again.
 * A cloud or a tree that would reach under one of [clear], the words and controls on the sky, is
 * left out.
 *
 * `home_scene.dart` places the phone's the same way, and both are held to
 * supabase/fixtures/home-scene/layout.json.
 */
export function placeScene(width: number, height: number, clear: readonly Box[]): PlacedPart[] {
  const scale = Math.min(1.5, Math.max(1, width / 600));
  const right = width - 400 * scale;
  const spare = Math.max(0, right);
  const foot = height - sceneFoot * scale;

  const cloud = (part: "cloud-1" | "cloud-2" | "cloud-3", x: number): PlacedPart => ({
    part,
    x,
    y: sceneParts[part].pivot[1] * (height / sceneFoot - scale),
    scale,
  });
  const tree = (part: "tree-1" | "tree-2" | "tree-3" | "tree-4", x: number): PlacedPart => {
    const [standX, standY] = sceneParts[part].pivot;
    return {
      part,
      x,
      y: height - ridgeAt(x + standX * scale, width) + (sink - standY) * scale,
      scale,
    };
  };

  const first = centre("far-1") * scale;
  const last = right + centre("far-2") * scale;
  const apart = (centre("far-2") - centre("far-1")) * scale;
  const gaps = Math.max(1, Math.round((last - first) / apart));

  const shown = ({ part, x, y, scale }: PlacedPart) => {
    const [left, top, end, bottom] = sceneParts[part].box;
    const reach = drifts(part) ? drift : 0;
    return !clear.some(
      (box) =>
        x + left * scale - reach < box.right &&
        box.left < x + end * scale + reach &&
        y + top * scale < box.bottom &&
        box.top < y + bottom * scale,
    );
  };

  return [
    ...[
      cloud("cloud-1", 0),
      cloud("cloud-2", right - 0.16 * spare),
      cloud("cloud-3", 0.2 * spare),
    ].filter(shown),
    ...Array.from({ length: gaps + 1 }, (_, i): PlacedPart => {
      const part = i === gaps || i % 2 === 1 ? "far-2" : "far-1";
      const at = first + ((last - first) * i) / gaps;
      return { part, x: at - centre(part) * scale, y: foot, scale };
    }),
    { part: "mid", x: right, y: foot, scale },
    { part: "near", x: 0, y: foot, scale },
    ...[tree("tree-1", 0), tree("tree-2", 0), tree("tree-3", right), tree("tree-4", right)].filter(
      shown,
    ),
  ];
}
