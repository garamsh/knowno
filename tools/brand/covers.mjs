// A note's covers, from the drawings in tools/brand/covers/, one SVG each, and covers.json beside
// them: the words that choose a cover by a note's name, the covers of a note nothing is known of,
// and each colour name's light and dark value. A drawing holds `-bg`, the ground; `-unknown` and
// `-known`, the same whole shapes unpainted and painted; and `-cut`, the line between the two.
import { readdirSync, readFileSync } from "node:fs";
import { basename, join } from "node:path";

/** The square every cover is drawn on. */
const box = 240;
/** The steps the cut's shape is read at down the square, and a cover's area is measured in. */
const steps = 20;
const themes = ["light", "dark"];

/** The points and curves of absolute M, L, H, V, C, Q and Z path data, as { command, numbers }, H and V written as L. */
function segments(d, where) {
  const out = [];
  let [x, y] = [0, 0];
  if (/[^MLHVCQZ\d\s.,-]/.test(d)) {
    throw new Error(`${where}: path data other than absolute M, L, H, V, C, Q and Z: ${d}`);
  }
  for (const [, command, rest] of d.matchAll(/([MLHVCQZ])([^MLHVCQZ]*)/g)) {
    const numbers = (rest.match(/-?(?:\d+\.?\d*|\.\d+)/g) ?? []).map(Number);
    if (command === "Z") {
      out.push({ command, numbers: [] });
      continue;
    }
    const size = { M: 2, L: 2, H: 1, V: 1, C: 6, Q: 4 }[command];
    for (let i = 0; i < numbers.length; i += size) {
      let part = numbers.slice(i, i + size);
      if (command === "H") part = [part[0], y];
      if (command === "V") part = [x, part[0]];
      [x, y] = part.slice(-2);
      out.push({ command: command === "M" && i === 0 ? "M" : "HVM".includes(command) ? "L" : command, numbers: part });
    }
  }
  return out;
}

/** [parts] turned and moved as an SVG [transform] of rotate(a x y) and translate(x y) says, to a hundredth. */
function moved(parts, transform = "", where) {
  const moves = [...transform.matchAll(/(\w+)\(([^)]*)\)/g)].map(([, name, list]) => {
    const [a, b, c] = list.trim().split(/[\s,]+/).map(Number);
    if (name === "translate") return ([x, y]) => [x + a, y + (b ?? 0)];
    if (name !== "rotate") throw new Error(`${where}: ${name} is no turn or move`);
    const [sin, cos] = [Math.sin((a * Math.PI) / 180), Math.cos((a * Math.PI) / 180)];
    const [cx, cy] = [b ?? 0, c ?? 0];
    return ([x, y]) => [cx + (x - cx) * cos - (y - cy) * sin, cy + (x - cx) * sin + (y - cy) * cos];
  });
  // The last of the list applies first.
  const move = (point) => moves.reduceRight((at, each) => each(at), point).map((n) => Math.round(n * 100) / 100);
  return parts.map(({ command, numbers }) => ({
    command,
    numbers: Array.from({ length: numbers.length / 2 }, (_, i) => move([numbers[2 * i], numbers[2 * i + 1]])).flat(),
  }));
}

/** [parts] as SVG path data. */
const pathData = (parts) => parts.map(({ command, numbers }) => command + numbers.join(" ")).join("");

/** [parts] as closed or open runs of points, each curve in 24 straight steps. */
function outline(parts) {
  const runs = [];
  let run = [];
  for (const { command, numbers: n } of parts) {
    if (command === "M") runs.push((run = [[n[0], n[1]]]));
    else if (command === "L") run.push([n[0], n[1]]);
    else if (command === "Z") run.push(run[0]);
    else {
      const from = run.at(-1);
      const controls = [from, ...Array.from({ length: n.length / 2 }, (_, i) => [n[2 * i], n[2 * i + 1]])];
      for (let i = 1; i <= 24; i++) {
        let level = controls;
        while (level.length > 1) {
          level = level.slice(1).map((p, j) => p.map((v, axis) => level[j][axis] + ((v - level[j][axis]) * i) / 24));
        }
        run.push(level[0]);
      }
    }
  }
  return runs;
}

/** Where the points of [runs], in order, cross the height [y], as [x, direction]. */
const crossings = (runs, y) =>
  runs.flatMap((run) =>
    run.slice(1).flatMap(([x2, y2], i) => {
      const [x1, y1] = run[i];
      if (y1 <= y === y2 <= y) return [];
      return [[x1 + ((y - y1) * (x2 - x1)) / (y2 - y1), y2 > y1 ? 1 : -1]];
    }),
  );

/** The distance of ([x], [y]) from the straight line between two points. */
function distance(x, y, [x1, y1], [x2, y2]) {
  const length = (x2 - x1) ** 2 + (y2 - y1) ** 2;
  const t = length && Math.min(1, Math.max(0, ((x - x1) * (x2 - x1) + (y - y1) * (y2 - y1)) / length));
  return Math.hypot(x - x1 - t * (x2 - x1), y - y1 - t * (y2 - y1));
}

/**
 * How far the cut moves sideways to have 0, 1/[steps], ... and all of the drawing's area on its left.
 * The area is every point of the square, one a unit, that a shape covers.
 */
function measure(shapes, cutAt) {
  const drawn = shapes.map(({ parts, width }) => ({ runs: outline(parts), width }));
  const right = [];
  for (let y = 0.5; y < box; y++) {
    const covered = new Uint8Array(box);
    for (const { runs, width } of drawn) {
      if (width) {
        for (const run of runs) {
          for (let i = 1; i < run.length; i++) {
            const [a, b] = [run[i - 1], run[i]];
            if (y < Math.min(a[1], b[1]) - width / 2 || y > Math.max(a[1], b[1]) + width / 2) continue;
            const from = Math.max(0, Math.floor(Math.min(a[0], b[0]) - width / 2));
            const to = Math.min(box, Math.ceil(Math.max(a[0], b[0]) + width / 2));
            for (let x = from; x < to; x++) if (distance(x + 0.5, y, a, b) <= width / 2) covered[x] = 1;
          }
        }
        continue;
      }
      const closed = runs.map((run) => [...run, run[0]]);
      const crossed = crossings(closed, y).sort((a, b) => a[0] - b[0]);
      let winding = 0;
      crossed.forEach(([x, direction], i) => {
        winding += direction;
        if (winding === 0) return;
        const to = Math.min(box, crossed[i + 1][0] - 0.5);
        for (let at = Math.max(0, Math.ceil(x - 0.5)); at < to; at++) covered[at] = 1;
      });
    }
    for (let x = 0; x < box; x++) if (covered[x]) right.push(x + 0.5 - cutAt(y));
  }
  right.sort((a, b) => a - b);
  const last = right.length - 1;
  return Array.from({ length: steps + 1 }, (_, i) => {
    if (i === 0) return Math.floor(right[0]) - 1;
    if (i === steps) return Math.ceil(right[last]) + 1;
    return Math.round(right[Math.round((last * i) / steps)] * 10) / 10;
  });
}

/** The cover drawn in tools/brand/covers/[name].svg. */
function read(folder, name, colours, parse) {
  const text = readFileSync(join(folder, `${name}.svg`), "utf8");
  const nodes = parse(/<svg[^>]*>([\s\S]*)<\/svg>/.exec(text)[1].replace(/<title>[^<]*<\/title>/, ""));
  const part = (suffix) => {
    const found = nodes.find(({ attrs }) => attrs.id === `${name}-${suffix}`);
    if (!found) throw new Error(`${name}.svg holds no ${name}-${suffix}`);
    return found;
  };
  const colour = (value) => {
    const found = /^var\(--([\w-]+)/.exec(value)?.[1];
    if (!found || !colours[found]) throw new Error(`${name}.svg: covers.json names no colour ${value}`);
    return found;
  };
  if (!text.includes(`viewBox="0 0 ${box} ${box}"`)) throw new Error(`${name}.svg is not on a ${box} square`);
  const shapes = (suffix) =>
    part(suffix).children.map(({ tag, attrs }) => {
      if (tag !== "path") throw new Error(`${name}.svg: ${name}-${suffix} holds more than plain paths`);
      const stroked = attrs.fill === "none";
      if (stroked && (attrs["stroke-linecap"] !== "round" || attrs["stroke-linejoin"] !== "round")) {
        throw new Error(`${name}.svg: a line of ${name}-${suffix} has no round ends`);
      }
      const d = pathData(moved(segments(attrs.d, `${name}.svg`), attrs.transform, `${name}.svg`));
      return { d, width: stroked ? Number(attrs["stroke-width"]) : 0, colour: colour(stroked ? attrs.stroke : attrs.fill) };
    });
  const [unknown, known] = [shapes("unknown"), shapes("known")];
  const same = (a, b) => a?.d === b?.d && a?.width === b?.width;
  if (unknown.length !== known.length || !known.every((shape, i) => same(shape, unknown[i]))) {
    throw new Error(`${name}.svg: ${name}-unknown and ${name}-known are not the same shapes`);
  }
  const [line] = outline(segments(part("cut").children[0].attrs.d, `${name}-cut`));
  // The cut is the outline's right side: the outermost crossing at each height.
  const cutAt = (y) => Math.max(...crossings([line], y).map(([x]) => x));
  const drawn = known.map(({ d, width, colour: painted }, i) => ({
    d,
    width,
    parts: segments(d, `${name}.svg`),
    colours: [unknown[i].colour, painted],
  }));
  return {
    name,
    ground: colour(part("bg").attrs.fill),
    shapes: drawn,
    cut: Array.from({ length: steps + 1 }, (_, i) => Math.round(cutAt((box * i) / steps) * 10) / 10),
    lines: measure(drawn, cutAt),
  };
}

/** [name] as the app's enum value: comb-pot as combPot. */
const camel = (name) => name.replace(/-(\w)/g, (_, letter) => letter.toUpperCase());

/** Opens a Dart file the generator lays out itself, a cover or a shape a line. */
const dartHead = (parent) => `// Written by tools/brand/generate.mjs from tools/brand/covers/; run make brand
// after changing one.
// dart format off
part of '${parent}';
`;

const dartString = (text) => `'${text}'`;

/** The app's cover names and words. */
function dartWords(names, { unknown, never, covers }) {
  const byKey = (field) =>
    Object.entries(covers).flatMap(([name, entry]) =>
      (entry[field] ?? []).map((key) => `  '${key}': Cover.${camel(name)},`),
    );
  const field = (name, items = []) => (items.length ? `${name}: [${items.map(dartString).join(", ")}], ` : "");
  return `${dartHead("cover.dart")}
/// The pictures a note's cover can hold, each stored under its [key].
enum Cover {
${names.map((name) => `  ${camel(name)}('${name}')`).join(",\n")};

  const Cover(this.key);

  final String key;
}

/// The covers of a note nothing is known of.
const _unknownCovers = [
${unknown.map((name) => `  Cover.${camel(name)},`).join("\n")}
];

/// The words of a name that is no study note's.
const _never = [
${never.map((word) => `  '${word}',`).join("\n")}
];

/// The words of a note's name that choose each cover.
const _coverWords = <Cover, _Words>{
${Object.entries(covers)
  .map(([name, { words, weak, not }]) =>
    `  Cover.${camel(name)}: _Words(${field("words", words)}${field("weak", weak)}${field("not", not)}),`,
  )
  .join("\n")}
};

/// The cover that means what an icon chosen before the covers did.
const _iconCovers = {
${byKey("icons").join("\n")}
};

/// The cover of a subject chosen when publishing, where one says it.
const _subjectCovers = {
${byKey("subjects").join("\n")}
};
`;
}

/** The app's cover drawings. */
function dartDrawings(drawn, colours) {
  const hex = (name, theme) => `Color(0xFF${colours[name][theme].slice(1).toUpperCase()})`;
  const call = { M: "moveTo", L: "lineTo", C: "cubicTo", Q: "quadraticBezierTo", Z: "close" };
  const path = ({ parts }) =>
    parts.map(({ command, numbers }) => `..${call[command]}(${numbers.join(", ")})`).join("");
  const shape = (each) =>
    `      _Shape(Path()${path(each)}, _Ink.${camel(each.colours[0])}, _Ink.${camel(each.colours[1])}${each.width ? `, width: ${each.width}` : ""}),`;
  const inks = [...new Set(drawn.flatMap(({ ground, shapes }) => [ground, ...shapes.flatMap((s) => s.colours)]))].sort();
  return `${dartHead("cover_tile.dart")}
/// The colours of the covers, light and dark.
enum _Ink {
${inks.map((name) => `  ${camel(name)}(${hex(name, 0)}, ${hex(name, 1)})`).join(",\n")};

  const _Ink(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// How far right of the square's left the cut stands at each twentieth of its
/// height, before it is moved.
const _cut = <double>[${drawn[0].cut.join(", ")}];

/// The drawing of [cover], built at each call.
_CoverDrawing _drawingOf(Cover cover) => switch (cover) {
${drawn
  .map(
    ({ name, ground, shapes, lines }) =>
      `  Cover.${camel(name)} => _CoverDrawing(\n    ground: _Ink.${camel(ground)},\n    lines: const [${lines.join(", ")}],\n    shapes: [\n${shapes.map(shape).join("\n")}\n    ],\n  ),`,
  )
  .join("\n")}
};
`;
}

/** The web's cover names, words and lines. */
function webCovers(drawn, { unknown, never, covers }) {
  const json = (value) => JSON.stringify(value);
  const byKey = (field) =>
    Object.entries(covers).flatMap(([name, entry]) => (entry[field] ?? []).map((key) => `  ${key}: ${json(name)},`));
  return `// Written by tools/brand/generate.mjs from tools/brand/covers/; run make brand after changing it.

/** The pictures a note's cover can hold, in the order /brand/covers-light.svg and -dark.svg hold them. */
export const covers = ${json(drawn.map(({ name }) => name))} as const;

/** A picture a note's cover can hold, by the name it is stored under. */
export type Cover = (typeof covers)[number];

/** The covers of a note nothing is known of. */
export const unknownCovers: readonly Cover[] = ${json(unknown)};

/** The words of a name that is no study note's. */
export const neverWords: readonly string[] = ${json(never)};

/** The words of a note's name that choose a cover, those that do only where no other cover's do, and those that hide one. */
export type CoverWords = { words?: string[]; weak?: string[]; not?: string[] };

export const coverWords: Partial<Record<Cover, CoverWords>> = {
${Object.entries(covers)
  .map(([name, { words, weak, not }]) => `  ${json(name)}: ${json({ words, weak, not })},`)
  .join("\n")}
};

/** The cover that means what an icon chosen before the covers did. */
export const iconCovers: Partial<Record<string, Cover>> = {
${byKey("icons").join("\n")}
};

/** The cover of a subject chosen when publishing, where one says it. */
export const subjectCovers: Partial<Record<string, Cover>> = {
${byKey("subjects").join("\n")}
};

/** How far each cover's cut moves, in ${box}ths of its side, to leave 0, 1/${steps}, ... and all of its area painted. */
export const coverLines: Record<Cover, readonly number[]> = {
${drawn.map(({ name, lines }) => `  ${json(name)}: ${json(lines)},`).join("\n")}
};
`;
}

/** The web's one file of covers in a theme: a column a cover, the unpainted ones over the painted. */
function sheet(drawn, colours, theme) {
  const hex = (name) => colours[name][theme];
  const cell = ({ ground, shapes }, column, row) =>
    `<svg x="${column * box}" y="${row * box}" width="${box}" height="${box}"><path fill="${hex(ground)}" d="M0 0H${box}V${box}H0Z"/>${shapes
      .map(({ d, width, colours: pair }) =>
        width
          ? `<path fill="none" stroke="${hex(pair[row])}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round" d="${d}"/>`
          : `<path fill="${hex(pair[row])}" d="${d}"/>`,
      )
      .join("")}</svg>`;
  const [width, height] = [drawn.length * box, 2 * box];
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${width} ${height}" width="${width}" height="${height}">${[0, 1]
    .map((row) => drawn.map((each, column) => cell(each, column, row)).join(""))
    .join("")}</svg>\n`;
}

/** The web's style of a cover: which theme's file it draws from, and the painted side cut along the line. */
function webStyle(drawn) {
  const percent = (n) => `${Math.round((n / box) * 100000) / 1000}%`;
  return `/* Written by tools/brand/generate.mjs from tools/brand/covers/; run make brand after changing one. */

:root {
  --covers: url("/brand/covers-light.svg");
}
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
    --covers: url("/brand/covers-dark.svg");
  }
}
:root[data-theme="dark"] {
  --covers: url("/brand/covers-dark.svg");
}

/* How far the cut is moved, a share of the cover's width: registered, so that it can be animated. */
@property --cover-line {
  syntax: "<percentage>";
  inherits: true;
  initial-value: 0%;
}

.cover,
.cover-painted {
  background-image: var(--covers);
  background-size: ${drawn.length * 100}% 200%;
  background-position: var(--cover-column) 0;
}

.cover-painted {
  background-position-y: 100%;
  clip-path: polygon(
    -200% 0,
${drawn[0].cut.map((x, i) => `    calc(${percent(x)} + var(--cover-line)) ${(i * 100) / steps}%`).join(",\n")},
    -200% 100%
  );
}

.cover-spread {
  animation: cover-spread 500ms ease-out;
}
@keyframes cover-spread {
  from {
    --cover-line: var(--cover-from);
  }
}
@media (prefers-reduced-motion: reduce) {
  .cover-spread {
    animation: none;
  }
}
`;
}

/** Every file the covers are written to, by its path; [parse] reads SVG markup into a tree, [prettier] lays out the web's. */
export async function coverFiles(root, parse, prettier) {
  const folder = join(root, "tools/brand/covers");
  const data = JSON.parse(readFileSync(join(folder, "covers.json"), "utf8"));
  const names = readdirSync(folder)
    .filter((file) => file.endsWith(".svg"))
    .map((file) => basename(file, ".svg"))
    .sort();
  for (const name of [...data.unknown, ...Object.keys(data.covers)]) {
    if (!names.includes(name)) throw new Error(`covers.json names ${name}, and tools/brand/covers/ holds no ${name}.svg`);
  }
  for (const name of names) {
    if (!data.unknown.includes(name) && !data.covers[name]) throw new Error(`covers.json does not name ${name}, which nothing would choose`);
  }
  const drawn = names.map((name) => read(folder, name, data.colours, parse));
  for (const { name, cut } of drawn) {
    if (String(cut) !== String(drawn[0].cut)) throw new Error(`${name}.svg cuts along another line than ${drawn[0].name}.svg`);
  }
  return {
    "app/lib/deck/src/cover_words.dart": dartWords(names, data),
    "app/lib/deck/src/cover_drawings.dart": dartDrawings(drawn, data.colours),
    "web/src/features/decks/cover-words.ts": await prettier.format(webCovers(drawn, data), { parser: "typescript", printWidth: 100 }),
    "web/src/styles/covers.css": await prettier.format(webStyle(drawn), { parser: "css", printWidth: 100 }),
    ...Object.fromEntries(themes.map((theme, i) => [`web/public/brand/covers-${theme}.svg`, sheet(drawn, data.colours, i)])),
  };
}
