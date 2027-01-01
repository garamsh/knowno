/**
 * 홈's meadow at the foot of a card, which never moves, as the phone's `CardMeadow`
 * (`card_meadow.dart`), whose places these are (ADR 0362).
 */
import type { ReactNode } from "react";

import { plants } from "./home-grass-drawings";

type Planted = [
  plant: keyof typeof plants,
  x: number,
  y: number,
  scaleX: number,
  scaleY: number,
  ink: "grass-1" | "grass-2" | "grass-3",
  flower?: "flower-y" | "flower-w",
];

const onRidge: Planted[] = [
  ["grass-low", 12, 43, 1, 0.96, "grass-1"],
  ["mound", 30, 38.8, 1.2, 1.05, "grass-3"],
  ["grass-tall", 50, 34.8, 0.85, 0.9, "grass-2"],
  ["grass-low", 70, 31.4, -0.8, 0.7, "grass-1"],
  ["grass-low", 96, 28, 0.7, 0.6, "grass-3"],
  ["grass-low", 236, 27.8, 0.75, 0.65, "grass-2"],
  ["grass-tall", 262, 31.1, -0.8, 0.95, "grass-3"],
  ["grass-tall", 282, 34.4, 1.1, 1.15, "grass-1"],
  ["grass-low", 300, 38, -0.7, 0.7, "grass-2"],
  ["mound", 322, 43, 1.1, 0.95, "grass-3"],
];

const onSlope: Planted[] = [
  ["flower-tulip", 46, 64, 1.05, 1.05, "grass-2", "flower-y"],
  ["grass-low", 60, 66, 1, 0.95, "grass-1"],
  ["grass-low", 98, 54, 0.7, 0.6, "grass-2"],
  ["grass-low", 244, 55, -0.75, 0.6, "grass-2"],
  ["flower-daisy", 284, 64, 1.05, 1.05, "grass-2", "flower-w"],
  ["grass-low", 270, 67, 0.95, 0.9, "grass-1"],
];

const atFeet: Planted[] = [
  ["grass-low", 129, 27, 0.8, 0.65, "grass-2"],
  ["grass-low", 206, 28, -0.8, 0.6, "grass-3"],
];

/** The hill's three shades, each from its top down past any card's foot. */
const hills = [
  "M-2 44Q167 0 336 44",
  "M-2 66C40 52 84 50 130 55C190 61 236 46 284 51C306 53 322 58 336 64",
  "M-2 116C50 102 96 118 150 112C214 106 262 98 336 112",
];

/** The frame 334 wide, its crest 22 under its top, cut at its sides by a narrower card. */
const frame =
  "pointer-events-none absolute -top-5.5 left-[calc(50%-var(--spacing)*41.75)] h-[calc(100%+var(--spacing)*5.5)] w-83.5";

/** [mascot] standing on the meadow's crest, and [children] on its slope. */
export function CardMeadow({ mascot, children }: { mascot: ReactNode; children: ReactNode }) {
  return (
    <>
      <div className="relative z-10 -mb-1 flex justify-center">{mascot}</div>
      <div className="relative">
        <svg aria-hidden data-meadow className={frame}>
          <Plants planted={onRidge} />
          {hills.map((top, i) => (
            <path key={top} d={`${top}V2000H-2Z`} fill={`var(--home-meadow-${String(i + 1)})`} />
          ))}
          <Plants planted={onSlope} />
        </svg>
        <svg aria-hidden className={`${frame} z-10`}>
          <Plants planted={atFeet} />
        </svg>
        <div className="relative">{children}</div>
      </div>
    </>
  );
}

const Plants = ({ planted }: { planted: Planted[] }) =>
  planted.map(([plant, x, y, scaleX, scaleY, ink, flower]) => (
    <g
      key={`${String(x)} ${String(y)}`}
      data-plant={plant}
      transform={`translate(${String(x)} ${String(y)}) scale(${String(scaleX)} ${String(scaleY)})`}
    >
      {plants[plant].shapes.map(({ role, d, width }, i) =>
        role === "line" ? (
          <path
            key={i}
            d={d}
            fill="none"
            stroke="var(--home-grass-line)"
            strokeWidth={width}
            strokeLinecap="round"
          />
        ) : (
          <path
            key={i}
            d={d}
            fill={`var(--home-${role === "eye" ? "flower-y" : role === "petal" ? (flower ?? ink) : ink})`}
          />
        ),
      )}
    </g>
  ));
