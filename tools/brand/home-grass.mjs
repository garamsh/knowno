// The grass on 홈's ground, from tools/brand/home-grass/: a drawing a plant, its root at (0, 0);
// meadow.svg, the ground's three shades on the scene's 400-wide frame, each far longer than a ground
// is; and grass.json, each colour name's light and dark value and every plant, back to front. A
// plant's `group` says what `y` is from: the ridge under it for `ridge`, drawn behind the mascot, and
// `crest`; the foot of the week's days for `days` and `under`; the ground's foot for `edge`.
import { readFileSync } from "node:fs";
import { join } from "node:path";

import { dartColours, webColours } from "./home-scene.mjs";
import { camel, dartPath, pathData, segments } from "./paths.mjs";

const source = "tools/brand/home-grass";
const groups = ["ridge", "crest", "days", "under", "edge"];

const ink = (value, where) => {
  const found = /^var\(--home-([\w-]+)/.exec(value)?.[1];
  if (!found) throw new Error(`${where}: no colour ${value}`);
  return found;
};

/**
 * A plant's shapes, back to front: `leaf` takes the plant's own colour, `petal` its flower's, and
 * `eye` and `line` are always one, the line [width] wide with round ends.
 */
function plant(folder, name, parse) {
  const markup = readFileSync(join(folder, `${name}.svg`), "utf8");
  const nodes = parse(/<svg[^>]*>([\s\S]*)<\/svg>/.exec(markup)[1]);
  const petals = nodes.filter(({ attrs }) => attrs.fill?.includes("--home-flower"));
  const shapes = nodes.map((node) => {
    const { attrs } = node;
    const stroked = attrs.fill === "none";
    const role = stroked ? "line" : node === petals[0] ? "petal" : node === petals[1] ? "eye" : "leaf";
    const expected = { line: "grass-line", leaf: "grass-2", eye: "flower-y" }[role];
    const colour = ink(stroked ? attrs.stroke : attrs.fill, name);
    if (expected && colour !== expected) throw new Error(`${name}.svg: a ${role} in ${colour}, not ${expected}`);
    return { role, parts: segments(attrs.d, name), width: stroked ? Number(attrs["stroke-width"]) : 0 };
  });
  // The curves' control points' box, which holds the curves; a circle's arc is within its ends' box
  // grown by them, and the one drawn is inside its petals.
  const points = shapes.flatMap(({ parts }) =>
    parts.flatMap(({ command, numbers }) => (command === "A" ? numbers.slice(-2) : numbers)),
  );
  const xs = points.filter((_, i) => i % 2 === 0);
  const ys = points.filter((_, i) => i % 2 === 1);
  return { name, shapes, box: [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)] };
}

function read(folder, parse) {
  const { colours, items } = JSON.parse(readFileSync(join(folder, "grass.json"), "utf8"));
  const names = [...new Set(items.map(({ shape }) => shape))].sort();
  const plants = names.map((name) => plant(folder, name, parse));
  for (const item of items) {
    const flowers = plants[names.indexOf(item.shape)].shapes.some(({ role }) => role === "petal");
    if (!groups.includes(item.group)) throw new Error(`grass.json: no group ${item.group}`);
    if (flowers !== "flower" in item) throw new Error(`grass.json: a ${item.shape} with ${item.flower ?? "no flower"}`);
    for (const name of [item.colour, item.flower]) {
      if (name && !colours[`home-${name}`]) throw new Error(`grass.json: no colour ${name}`);
    }
  }
  const markup = readFileSync(join(folder, "meadow.svg"), "utf8");
  const meadow = parse(/<svg[^>]*>([\s\S]*)<\/svg>/.exec(markup)[1]).map(({ attrs }) => ({
    name: attrs.id,
    parts: segments(attrs.d, "meadow.svg"),
  }));
  return { colours, items, plants, meadow };
}

function dartGrass({ colours, items, plants, meadow }) {
  return `// Written by tools/brand/generate.mjs from ${source}/; run make brand
// after changing it.
// dart format off
part of 'home_grass.dart';

/// The colours of the grass, light and dark.
enum GrassInk {
${dartColours(colours)};

  const GrassInk(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// The plants, each its box about its root.
enum GrassPlant {
${plants.map(({ name, box }) => `  ${camel(name)}(Rect.fromLTRB(${box.join(", ")}))`).join(",\n")};

  const GrassPlant(this.box);

  final Rect box;
}

/// The shapes of [plant], back to front, built at each call.
List<_Shape> _shapesOf(GrassPlant plant) => switch (plant) {
${plants
  .map(
    ({ name, shapes }) =>
      `  GrassPlant.${camel(name)} => [\n${shapes
        .map(({ role, parts, width }) => `    _Shape(${dartPath(parts)}, _Role.${role}${width ? `, width: ${width}` : ""}),`)
        .join("\n")}\n  ],`,
  )
  .join("\n")}
};

/// The ground's shades below the hill, back to front on the 400-wide frame.
${meadow
  .slice(1)
  .map(({ name, parts }) => `Path _${camel(name)}() => ${dartPath(parts)};`)
  .join("\n")}

/// Every plant, back to front on the 400-wide frame.
const _items = [
${items
  .map(
    ({ group, shape, x, y, scaleX, scaleY, at, colour, flower }) =>
      `  _Item(_Group.${group}, GrassPlant.${camel(shape)}, ${x}, ${y}, ${scaleX}, ${scaleY}, ${at}, GrassInk.${camel(colour)}${flower ? `, GrassInk.${camel(flower)}` : ""}),`,
  )
  .join("\n")}
];
`;
}

function webGrass({ items, plants, meadow }) {
  return `// Written by tools/brand/generate.mjs from ${source}/; run make brand after changing it.

type Shape = { role: "leaf" | "line" | "petal" | "eye"; d: string; width: number };

/** The plants, each its box about its root, as left, top, right and bottom, and its shapes, back to front. */
export const plants = {
${plants
  .map(
    ({ name, box, shapes }) =>
      `${JSON.stringify(name)}: { box: [${box.join(", ")}], shapes: ${JSON.stringify(
        shapes.map(({ role, parts, width }) => ({ role, d: pathData(parts), width })),
      )} },`,
  )
  .join("\n")}
} satisfies Record<string, { box: [number, number, number, number]; shapes: Shape[] }>;

/** The ground's shades below the hill, back to front on the 400-wide frame. */
export const meadow = {
${meadow
  .slice(1)
  .map(({ name, parts }) => `${JSON.stringify(name)}: ${JSON.stringify(pathData(parts))},`)
  .join("\n")}
};

export type GrassItem = {
  group: ${groups.map((name) => JSON.stringify(name)).join(" | ")};
  shape: keyof typeof plants;
  x: number;
  y: number;
  scaleX: number;
  scaleY: number;
  at: number;
  colour: string;
  flower?: string;
};

/** Every plant, back to front on the 400-wide frame. */
export const grassItems: readonly GrassItem[] = ${JSON.stringify(items)};
`;
}

/** Every file the grass is written to, by its path; [parse] reads SVG markup into a tree, [prettier] lays out the web's. */
export async function homeGrassFiles(root, parse, prettier) {
  const data = read(join(root, source), parse);
  return {
    "app/lib/design/home_grass_drawings.dart": dartGrass(data),
    "web/src/design/home-grass-drawings.ts": await prettier.format(webGrass(data), { parser: "typescript", printWidth: 100 }),
    "web/src/styles/home-grass.css": await prettier.format(webColours(data.colours, source), { parser: "css", printWidth: 100 }),
  };
}
