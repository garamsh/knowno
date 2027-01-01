// 홈's scene, from tools/brand/home-scene/scene.svg, its parts named by id on a 400-wide frame, and
// scene.json beside it: the height of the sky's foot in that frame, the point each part that moves
// stands on or turns about, and each colour name's light and dark value. The sky and the ground are
// the theme's own colours, and the ground's curve each client's own, so neither is written.
import { readFileSync } from "node:fs";
import { join } from "node:path";

import { camel, dartPath, moved, pathData, segments } from "./paths.mjs";

const file = "home-scene/scene.svg";

/** The paths of [node], each in the frame's units, with the scale its groups draw its line at. */
function* paths(node, transform = "", scale = 1) {
  const own = [transform, node.attrs.transform].filter(Boolean).join(" ");
  const by = Math.abs(Number(/scale\((-?[\d.]+)/.exec(node.attrs.transform ?? "")?.[1] ?? 1)) * scale;
  if (node.tag === "g") {
    for (const child of node.children) yield* paths(child, own, by);
  } else if (node.tag === "path") {
    yield { attrs: node.attrs, transform: own, scale: by };
  } else {
    throw new Error(`${file}: a ${node.tag} in a part`);
  }
}

const tenth = (n) => Math.round(n * 10) / 10;

/** The scene's parts in the order they are drawn, by name: its shapes, its box and its pivot, if any. */
function read(folder, { colours, pivots }, parse) {
  const nodes = parse(/<svg[^>]*>([\s\S]*)<\/svg>/.exec(readFileSync(join(folder, "scene.svg"), "utf8"))[1]);
  const colour = (value) => {
    const found = /^var\(--([\w-]+)/.exec(value)?.[1];
    if (!found || !colours[found]) throw new Error(`${file}: scene.json names no colour ${value}`);
    return found;
  };
  const parts = nodes
    .filter(({ attrs }) => attrs.id !== "sky" && attrs.id !== "ground")
    // Each far mountain is a part: a wide screen draws more of them.
    .flatMap((node) =>
      node.attrs.id === "far"
        ? node.children.map((child, i) => ({ name: `far-${i + 1}`, node: child }))
        : [{ name: node.attrs.id, node }],
    )
    .map(({ name, node }) => {
      const shapes = [...paths(node)].map(({ attrs, transform, scale }) => {
        const stroked = attrs.fill === "none";
        if (stroked && attrs["stroke-linecap"] !== "round") throw new Error(`${file}: a line of ${name} has no round ends`);
        return {
          parts: moved(segments(attrs.d, file), transform, file).map(({ command, numbers }) => ({
            command,
            numbers: numbers.map(tenth),
          })),
          width: stroked ? tenth(Number(attrs["stroke-width"]) * scale) : 0,
          colour: colour(stroked ? attrs.stroke : attrs.fill),
        };
      });
      const points = shapes.flatMap(({ parts }) => parts.flatMap(({ numbers }) => numbers));
      const xs = points.filter((_, i) => i % 2 === 0);
      const ys = points.filter((_, i) => i % 2 === 1);
      // The curves' control points' box, which holds the curves.
      const box = [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)];
      return { name, shapes, box, pivot: pivots[name] };
    });
  for (const name of Object.keys(pivots)) {
    if (!parts.some((part) => part.name === name)) throw new Error(`scene.json names ${name}, which ${file} does not hold`);
  }
  return parts;
}

/** The app's scene: each part's name, box and pivot, and its shapes. */
function dartScene(parts, { foot, colours }) {
  return `// Written by tools/brand/generate.mjs from tools/brand/home-scene/; run make
// brand after changing it.
// dart format off
part of 'home_scene.dart';

/// Where the sky's foot is on the 400-wide frame the scene is drawn on.
const _foot = ${foot}.0;

/// The colours of the scene, light and dark.
enum _Ink {
${dartColours(colours)};

  const _Ink(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// The scene's parts, back to front, each its box and, for one that moves, the
/// point it stands on, on the frame.
enum ScenePart {
${parts
  .map(({ name, box, pivot }) => `  ${camel(name)}(Rect.fromLTRB(${box.join(", ")})${pivot ? `, Offset(${pivot.join(", ")})` : ""})`)
  .join(",\n")};

  const ScenePart(this.box, [this.pivot]);

  final Rect box;
  final Offset? pivot;
}

/// The shapes of [part], back to front on the frame, built at each call.
List<_Shape> _shapesOf(ScenePart part) => switch (part) {
${parts
  .map(
    ({ name, shapes }) =>
      `  ScenePart.${camel(name)} => [\n${shapes
        .map(
          (shape) =>
            `    _Shape(${dartPath(shape.parts)}, _Ink.${camel(shape.colour.replace("home-", ""))}${shape.width ? `, width: ${shape.width}` : ""}),`,
        )
        .join("\n")}\n  ],`,
  )
  .join("\n")}
};
`;
}

/** The web's scene: the same parts, each part's shapes as markup for an inline SVG. */
function webScene(parts, { foot }) {
  const shape = ({ parts: data, width, colour }) =>
    width
      ? `<path fill="none" stroke="var(--${colour})" stroke-width="${width}" stroke-linecap="round" d="${pathData(data)}"/>`
      : `<path fill="var(--${colour})" d="${pathData(data)}"/>`;
  return `// Written by tools/brand/generate.mjs from tools/brand/home-scene/; run make brand after changing it.

/** Where the sky's foot is on the 400-wide frame the scene is drawn on. */
export const sceneFoot = ${foot};

/** The scene's parts, back to front: each its box, as left, top, right and bottom, the point it stands on where it moves, and its shapes, on the frame. */
export const sceneParts = {
${parts
  .map(
    ({ name, box, pivot, shapes }) =>
      `${JSON.stringify(name)}: { box: [${box.join(", ")}], pivot: ${pivot ? `[${pivot.join(", ")}]` : "null"}, markup: '${shapes.map(shape).join("")}' },`,
  )
  .join("\n")}
} as const;
`;
}

/** The web's [colours] written from [folder], by the theme's choice as globals.css makes it. */
export function webColours(colours, folder) {
  const set = (theme) =>
    Object.entries(colours)
      .map(([name, values]) => `--${name}: ${values[theme].toLowerCase()};`)
      .join("\n");
  return `/* Written by tools/brand/generate.mjs from ${folder}/; run make brand after changing it. */

:root {
${set(0)}
}
@media (prefers-color-scheme: dark) {
:root:not([data-theme="light"]) {
${set(1)}
}
}
:root[data-theme="dark"] {
${set(1)}
}
`;
}

/** The app's [colours] as the cases of an enum of their light and dark values. */
export const dartColours = (colours) => {
  const hex = (value) => `Color(0xFF${value.slice(1).toUpperCase()})`;
  return Object.entries(colours)
    .map(([name, [light, dark]]) => `  ${camel(name.replace("home-", ""))}(${hex(light)}, ${hex(dark)})`)
    .join(",\n");
};

/** Every file 홈's scene is written to, by its path; [parse] reads SVG markup into a tree, [prettier] lays out the web's. */
export async function homeSceneFiles(root, parse, prettier) {
  const folder = join(root, "tools/brand/home-scene");
  const data = JSON.parse(readFileSync(join(folder, "scene.json"), "utf8"));
  const parts = read(folder, data, parse);
  return {
    "app/lib/home/src/home_scene_drawings.dart": dartScene(parts, data),
    "web/src/design/home-scene-drawings.ts": await prettier.format(webScene(parts, data), { parser: "typescript", printWidth: 100 }),
    "web/src/styles/home-scene.css": await prettier.format(webColours(data.colours, "tools/brand/home-scene"), { parser: "css", printWidth: 100 }),
  };
}
