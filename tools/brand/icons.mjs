// The icons, from the drawings in tools/brand/icons/, one SVG each on a 24 square, and icons.json
// beside them, each colour name's light and dark value. A drawing's `ink` is the colour of the text
// around it, so one of ink alone is a tool icon, always of one colour. `<name>-one.svg` is what
// `<name>` draws in one colour, where its own shapes would run together.
import { readdirSync, readFileSync } from "node:fs";
import { basename, join } from "node:path";

import { camel, dartPath, moved, pathData, segments } from "./paths.mjs";

/** The square every icon is drawn on. */
const box = 24;

/** The shapes of [name].svg, back to front, a filled one of [width] 0; an ink of null is the text's. */
function read(folder, name, colours, parse) {
  const file = `${name}.svg`;
  const text = readFileSync(join(folder, file), "utf8");
  if (!text.includes(`viewBox="0 0 ${box} ${box}"`)) throw new Error(`${file} is not on a ${box} square`);
  const nodes = parse(/<svg[^>]*>([\s\S]*)<\/svg>/.exec(text)[1].replace(/<title>[^<]*<\/title>/, ""));
  return nodes.map(({ tag, attrs }) => {
    if (tag !== "path") throw new Error(`${file} holds more than plain paths`);
    const stroked = attrs.fill === "none";
    if (stroked && (attrs["stroke-linecap"] !== "round" || attrs["stroke-linejoin"] !== "round")) {
      throw new Error(`${file}: a line has no round ends`);
    }
    if (!stroked && attrs["fill-rule"] !== "evenodd") throw new Error(`${file}: a filled shape is not evenodd`);
    const value = stroked ? attrs.stroke : attrs.fill;
    const ink = /^var\(--icon-([\w-]+)/.exec(value)?.[1];
    if (!ink || (ink !== "ink" && !colours[ink])) throw new Error(`${file}: icons.json names no colour ${value}`);
    const parts = moved(segments(attrs.d, file), attrs.transform, file);
    return { parts, width: stroked ? Number(attrs["stroke-width"]) : 0, ink: ink === "ink" ? null : ink };
  });
}

/** The app's icon names, colours and drawings. */
function dartIcons(drawn, colours) {
  const hex = (value) => `Color(0xFF${value.slice(1).toUpperCase()})`;
  const shape = ({ parts, width, ink }) =>
    `    _IconShape(${dartPath(parts)}${ink ? `, ink: _IconInk.${camel(ink)}` : ""}${width ? `, width: ${width}` : ""}),`;
  const cases = (field) =>
    drawn
      .filter((icon) => icon[field])
      .map((icon) => `  AppGlyph.${camel(icon.name)} => [\n${icon[field].map(shape).join("\n")}\n  ],`)
      .join("\n");
  return `// Written by tools/brand/generate.mjs from tools/brand/icons/; run make brand
// after changing one.
// dart format off
part of 'app_icon.dart';

/// The icons, each named as its drawing.
enum AppGlyph {
${drawn.map(({ name }) => `  ${camel(name)}`).join(",\n")}
}

/// The colours of the icons, light and dark.
enum _IconInk {
${Object.entries(colours)
  .map(([name, [light, dark]]) => `  ${camel(name)}(${hex(light)}, ${hex(dark)})`)
  .join(",\n")};

  const _IconInk(this.light, this.dark);

  final Color light;
  final Color dark;
}

/// The shapes of [glyph], built at each call.
List<_IconShape> _shapesOf(AppGlyph glyph) => switch (glyph) {
${cases("shapes")}
};

/// The shapes [glyph] draws in one colour, where they are not its own.
List<_IconShape>? _oneColourShapesOf(AppGlyph glyph) => switch (glyph) {
${cases("one")}
  _ => null,
};
`;
}

/** The web's icon names and drawings. */
function webIcons(drawn) {
  const shapes = (list) =>
    JSON.stringify(
      list.map(({ parts, width, ink }) => ({ d: pathData(parts), ...(ink && { ink }), ...(width && { width }) })),
    );
  const table = (field) =>
    drawn
      .filter((icon) => icon[field])
      .map((icon) => `  ${JSON.stringify(icon.name)}: ${shapes(icon[field])},`)
      .join("\n");
  return `// Written by tools/brand/generate.mjs from tools/brand/icons/; run make brand after changing one.

/** A shape of an icon: a line [width] wide or else filled, in the colour --icon-[ink] or else the text's. */
export type IconShape = { d: string; ink?: string; width?: number };

const drawings = {
${table("shapes")}
} satisfies Record<string, IconShape[]>;

/** The icons, each named as its drawing. */
export type AppGlyph = keyof typeof drawings;

export const iconDrawings: Record<AppGlyph, readonly IconShape[]> = drawings;

/** What an icon draws in one colour, where it is not its own shapes. */
export const oneColourDrawings: Partial<Record<AppGlyph, readonly IconShape[]>> = {
${table("one")}
};
`;
}

/** The web's icon colours in each theme. */
function webStyle(colours) {
  const set = (theme) =>
    Object.entries(colours)
      .map(([name, values]) => `--icon-${name}: ${values[theme].toLowerCase()};`)
      .join("\n");
  return `/* Written by tools/brand/generate.mjs from tools/brand/icons/; run make brand after changing one. */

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

/** Every file the icons are written to, by its path; [parse] reads SVG markup into a tree, [prettier] lays out the web's. */
export async function iconFiles(root, parse, prettier) {
  const folder = join(root, "tools/brand/icons");
  const { colours } = JSON.parse(readFileSync(join(folder, "icons.json"), "utf8"));
  const files = readdirSync(folder)
    .filter((file) => file.endsWith(".svg"))
    .map((file) => basename(file, ".svg"))
    .sort();
  const names = files.filter((name) => !name.endsWith("-one"));
  for (const name of files) {
    if (!names.includes(name.replace(/-one$/, ""))) throw new Error(`tools/brand/icons/ holds ${name}.svg and no icon it stands for`);
  }
  const drawn = names.map((name) => ({
    name,
    shapes: read(folder, name, colours, parse),
    one: files.includes(`${name}-one`) && read(folder, `${name}-one`, colours, parse),
  }));
  return {
    "app/lib/design/app_icon_drawings.dart": dartIcons(drawn, colours),
    "web/src/design/icon-drawings.ts": await prettier.format(webIcons(drawn), { parser: "typescript", printWidth: 100 }),
    "web/src/styles/icons.css": await prettier.format(webStyle(colours), { parser: "css", printWidth: 100 }),
  };
}
