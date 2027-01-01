"use client";

import { type CSSProperties, useEffect, useRef, useState } from "react";

import { grassItems, meadow, plants } from "./home-grass-drawings";
import {
  grownBy,
  meadowShare,
  type PlacedPlant,
  placeGrass,
  placeRidge,
  sizeAt,
} from "./home-grass-layout";
import { type Box } from "./home-scene-layout";

/** How far above the ground the layer reaches, for the plants below the hill's crest. */
const above = 64;

/**
 * The styles of what is drawn in the current colour as the ground's shade [name] in a grass of
 * [days]: from the ground's own to the meadow's. While [growing], it comes from the shade of a grass
 * a day younger (globals.css).
 */
export function meadowShade(name: 1 | 2 | 3, days: number, growing: boolean) {
  const style: CSSProperties & Record<`--${string}`, string> = { color: meadowColour(name, days) };
  if (growing) style["--grass-from"] = meadowColour(name, days - 1);
  return { className: growing ? "grass-shade-grows" : "", style };
}

const meadowColour = (name: 1 | 2 | 3, days: number) =>
  `color-mix(in srgb, var(--home-meadow-${String(name)}) ${(meadowShare(grownBy(days)) * 100).toFixed(1)}%, var(--color-ground))`;

/**
 * 홈's ground under its words, [days] of grass grown on it: the meadow's shades and the plants on
 * them, filling the element it is in and, below 1024 px, on to the screen's edges as [className]
 * says (ADR 0342). Decorative. The plants stand once the browser has measured the ground and what
 * is marked with `grassClear` and `grassDays` in it. While [growing], the last of [days] grows on it
 * (ADR 0351).
 */
export function HomeGrass({
  days,
  growing = false,
  className,
}: {
  days: number;
  growing?: boolean;
  className: string;
}) {
  const root = useRef<HTMLDivElement>(null);
  const [ground, setGround] = useState<{
    width: number;
    height: number;
    row: Box | null;
    placed: PlacedPlant[];
  } | null>(null);

  // Runs after every render, since a refresh of 홈 may have drawn other words.
  useEffect(() => {
    const layer = root.current;
    const parent = layer?.parentElement;
    if (!layer || !parent || days === 0 || typeof ResizeObserver !== "function") return;
    const marked = [...parent.querySelectorAll("[data-grass-clear]")];
    const row = parent.querySelector("[data-grass-days]");
    const observer = new ResizeObserver(() => {
      const { left, top, width, height } = layer.getBoundingClientRect();
      if (width === 0) return;
      const on = (element: Element): Box => {
        const box = element.getBoundingClientRect();
        return {
          left: box.left - left,
          top: box.top - top - above,
          right: box.right - left,
          bottom: box.bottom - top - above,
        };
      };
      const at = row && on(row);
      const next = {
        width,
        height: height - above,
        row: at,
        placed: placeGrass(width, height - above, at, marked.map(on)),
      };
      setGround((now) => (JSON.stringify(now) === JSON.stringify(next) ? now : next));
    });
    for (const element of [layer, parent, ...marked, ...(row ? [row] : [])]) {
      observer.observe(element);
    }
    return () => {
      observer.disconnect();
    };
  });

  if (days === 0) return null;
  const shade = meadowShade(1, days, growing);
  return (
    <div
      ref={root}
      aria-hidden
      data-grass={days}
      className={`pointer-events-none absolute -top-16 -z-10 overflow-hidden lg:rounded-b-card ${className}`}
    >
      {/* From a pixel over the sky's foot, so no line of the sky shows between the two. */}
      <div
        className={`absolute inset-x-0 top-[calc(4rem-1px)] bottom-0 bg-current ${shade.className}`}
        style={shade.style}
      />
      {ground && (
        <svg
          width={ground.width}
          height={ground.height + above}
          className="grass absolute top-0 left-0"
        >
          <g transform={`translate(0 ${String(above)})`}>
            <path
              d={meadow["meadow-2"]}
              transform={shadeAt(ground.width, 0, 413)}
              fill="currentColor"
              {...meadowShade(2, days, growing)}
            />
            {ground.row && (
              <path
                d={meadow["meadow-3"]}
                transform={shadeAt(ground.width, ground.row.bottom, 508)}
                fill="currentColor"
                {...meadowShade(3, days, growing)}
              />
            )}
            <Plants placed={ground.placed} days={days} growing={growing} />
          </g>
        </svg>
      )}
    </div>
  );
}

/** The 400-wide frame over [width], its height [from] at [y]. */
const shadeAt = (width: number, y: number, from: number) =>
  `translate(0 ${(y - from).toFixed(1)}) scale(${(width / 400).toFixed(4)} 1)`;

/** The plants on a ridge [width] wide, behind the mascot, the ridge at [height] at its sides. */
export function RidgeGrass({
  width,
  height,
  days,
  growing,
}: {
  width: number;
  height: number;
  days: number;
  growing: boolean;
}) {
  return (
    <svg width={width} height={height} className="grass absolute top-0 left-0 overflow-visible">
      <g transform={`translate(0 ${height.toFixed(1)})`}>
        <Plants placed={placeRidge(width)} days={days} growing={growing} />
      </g>
    </svg>
  );
}

function Plants({
  placed,
  days,
  growing,
}: {
  placed: readonly PlacedPlant[];
  days: number;
  growing: boolean;
}) {
  const grown = grownBy(days);
  const before = grownBy(days - 1);
  return placed.map(({ item, x, y, scale, flip }, index) => {
    const plant = grassItems[item];
    const size = plant ? sizeAt(plant, grown) * scale : 0;
    if (!plant || size === 0) return null;
    const { shape, scaleX, scaleY, colour, flower } = plant;
    // How much of its size it had a day before.
    const from = growing ? (sizeAt(plant, before) * scale) / size : 1;
    const style: CSSProperties & Record<"--grass-from", string> = {
      "--grass-from": from.toFixed(3),
    };
    const across = scaleX * size * (flip ? -1 : 1);
    const shapes = plants[shape].shapes.map(({ role, d, width }, i) =>
      role === "line" ? (
        // The pale grass between the days has no crease.
        colour === "grass-soft" ? null : (
          <path
            key={i}
            d={d}
            fill="none"
            stroke="var(--home-grass-line)"
            strokeWidth={width}
            strokeLinecap="round"
          />
        )
      ) : (
        <path
          key={i}
          d={d}
          fill={`var(--home-${role === "eye" ? "flower-y" : role === "petal" ? (flower ?? colour) : colour})`}
        />
      ),
    );
    return (
      <g
        key={index}
        data-plant={shape}
        transform={`translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${across.toFixed(3)} ${(scaleY * size).toFixed(3)})`}
      >
        {from === 1 ? (
          shapes
        ) : (
          <g className="grass-grows" style={style}>
            {shapes}
          </g>
        )}
      </g>
    );
  });
}
