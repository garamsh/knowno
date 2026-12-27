import { type GrassItem, grassItems, plants } from "./home-grass-drawings";
import { type Box, ridgeAt } from "./home-scene-layout";

/**
 * Where a plant is drawn: a point p of its drawing at (x, y) + p * scale, [flip] mirroring it, [item]
 * its place in `grassItems`. `y` is down from where the sky meets the ground at its sides.
 */
export type PlacedPlant = { item: number; x: number; y: number; scale: number; flip: boolean };

/** How many days a full grass has grown by, as `grassFull` of the study days counts them. */
export const fullGrass = 60;

/** How far a grass of [days], 0 to `fullGrass`, has grown, from 0 to 1. */
export const grownBy = (days: number) => Math.sqrt(Math.min(1, Math.max(0, days / fullGrass)));

/** How much of the way from the ground's colour to the meadow's a grass [grown] so far is. */
export const meadowShare = (grown: number) => Math.min(1, grown * 1.25);

/** The height under which a plant reads as a dot. */
const least = 10;

/**
 * How large [item] is drawn in a grass [grown] so far, from 0, not there yet, to 1: from the first at
 * least `least` high, or whole where it is lower than that.
 */
export function sizeAt(item: GrassItem, grown: number): number {
  const share = Math.min(1, Math.max(0, (grown - item.at) / 0.2));
  if (share === 0) return 0;
  const [, top, , bottom] = plants[item.shape].box;
  return Math.max(Math.min(1, least / ((bottom - top) * item.scaleY)), share * (2 - share));
}

/** The frame's width, and how far apart its days stand. */
const frame = 400;
const framePitch = 52.7;

/** The width of a day's circle, and how much a plant keeps clear of it. */
const circle = 28;
const around = 2;

/** The grass grows with a ground wider than 600, by half at most, as the scene over it does. */
const scaleOf = (width: number) => Math.min(1.5, Math.max(1, width / 600));

/** How far past a side of the ground a plant still stands. */
const past = 6;

/**
 * Every plant of the groups [across], in frames side by side over [width], one in the middle and
 * every other mirrored, the outer ones cut at the sides where an even number fits.
 */
function tiled(
  width: number,
  across: readonly GrassItem["group"][],
  place: (item: GrassItem, x: number) => number,
): PlacedPlant[] {
  const scale = scaleOf(width);
  const count = Math.max(1, Math.round(width / (frame * scale)));
  const tile = width / count;
  const beside = Math.floor(count / 2);
  return grassItems.flatMap((item, index) =>
    across.includes(item.group)
      ? Array.from({ length: 2 * beside + 1 }, (_, i) => {
          const flip = (i - beside) % 2 !== 0;
          const from = width / 2 + tile * (i - beside - 0.5);
          const x = from + (tile * (flip ? frame - item.x : item.x)) / frame;
          return { item: index, x, y: place(item, x), scale, flip };
        }).filter(({ x }) => x > -past && x < width + past)
      : [],
  );
}

/** The plants on the ridge, which stand behind the mascot, on a sky [width] wide (ADR 0342). */
export const placeRidge = (width: number): PlacedPlant[] =>
  tiled(width, ["ridge"], (item, x) => item.y * scaleOf(width) - ridgeAt(x, width));

/**
 * The plants on a ground [width] by [height], back to front (ADR 0342). Each group keeps to what it
 * was drawn by: those below the crest to the ridge, those between and under the week's days to
 * [days], the box of its row, and those at the sides to the ground's foot. One that would touch a
 * day, or one of [clear], the words on the ground, is left out; without [days] so are those drawn
 * by them.
 *
 * `home_grass.dart` places the phone's the same way, and both are held to
 * supabase/fixtures/home-scene/grass.json.
 */
export function placeGrass(
  width: number,
  height: number,
  days: Box | null,
  clear: readonly Box[],
): PlacedPlant[] {
  const scale = scaleOf(width);
  const kept = [...clear, ...(days ? dayBoxes(days) : [])];
  const pitch = days ? (days.right - days.left + 8) / 7 : 0;
  const between = days
    ? grassItems.flatMap((item, index) =>
        item.group === "days"
          ? [
              {
                item: index,
                x: (days.left + days.right) / 2 + (item.x - frame / 2) * (pitch / framePitch),
                y: days.bottom + item.y,
                scale: 1,
                flip: false,
              },
            ]
          : [],
      )
    : [];
  const sides = grassItems.flatMap((item, index) =>
    item.group === "edge"
      ? [
          {
            item: index,
            x: item.x < frame / 2 ? item.x * scale : width - (frame - item.x) * scale,
            y: height + item.y * scale,
            scale,
            flip: false,
          },
        ]
      : [],
  );
  return [
    ...tiled(width, ["crest"], (item, x) => item.y * scale - ridgeAt(x, width)),
    ...between,
    ...(days ? tiled(width, ["under"], (item) => days.bottom + item.y * scale) : []),
    ...sides,
  ].filter((plant) => !kept.some((box) => touches(plant, box)));
}

/** What each day of the row [days] fills: its circle, and its weekday, "오늘" the widest, under it. */
function dayBoxes({ left, top, right, bottom }: Box): Box[] {
  const column = (right - left - 6 * 8) / 7;
  const round = Math.min(circle, column);
  const name = bottom - top - round;
  return Array.from({ length: 7 }, (_, i) => {
    const middle = left + column / 2 + i * (column + 8);
    const box = (half: number, from: number, to: number) => ({
      left: middle - half,
      top: from,
      right: middle + half,
      bottom: to,
    });
    return [
      box(round / 2 + around, top - around, top + round + around),
      box(Math.min(column / 2, name * (i === 6 ? 0.9 : 0.6)), top + round, bottom),
    ];
  }).flat();
}

function touches({ item, x, y, scale, flip }: PlacedPlant, box: Box): boolean {
  const { shape, scaleX, scaleY } = grassItems[item] as GrassItem;
  const [left, top, right, bottom] = plants[shape].box;
  const across = scaleX * scale * (flip ? -1 : 1);
  return (
    x + Math.min(left * across, right * across) < box.right &&
    box.left < x + Math.max(left * across, right * across) &&
    y + top * scaleY * scale < box.bottom &&
    box.top < y + bottom * scaleY * scale
  );
}
