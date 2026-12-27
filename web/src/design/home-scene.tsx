"use client";

import { type CSSProperties, useEffect, useRef, useState } from "react";

import { meadowShade, RidgeGrass } from "./home-grass";
import { drifts, type PlacedPart, placeScene, type ScenePart } from "./home-scene-layout";
import { sceneFoot, sceneParts } from "./home-scene-drawings";

/** How long each moving part takes to go out and back, in seconds, as the phone's. */
const periods: Partial<Record<ScenePart, number>> = {
  "cloud-1": 46,
  "cloud-2": 38,
  "cloud-3": 54,
  "tree-1": 5.2,
  "tree-2": 6.4,
  "tree-3": 4.6,
  "tree-4": 5.8,
};

/**
 * 홈's scene behind the sky's words, filling the section it is in: clouds, mountains and trees, and
 * the ground's hill at its foot (ADR 0327). Decorative.
 *
 * The mountains are drawn by the server. Once the browser has measured the sky and what is marked
 * with `sceneClear` in it, every part has its place (`placeScene`), and the clouds and trees fade
 * in. They move in CSS alone, each in its own layer, and stand still under reduce motion. The hill
 * takes the meadow's colour, with its plants, as far as [grass] days have grown it (ADR 0342), the
 * last of them growing on it while [growing] (ADR 0351).
 */
export function HomeScene({ grass = 0, growing = false }: { grass?: number; growing?: boolean }) {
  const root = useRef<HTMLDivElement>(null);
  const [scene, setScene] = useState<{
    width: number;
    height: number;
    placed: PlacedPart[];
  } | null>(null);

  // Runs after every render, since a refresh of 홈 may have drawn other words.
  useEffect(() => {
    const layer = root.current;
    const sky = layer?.parentElement;
    if (!layer || !sky || typeof ResizeObserver !== "function") return;
    const marked = [...sky.querySelectorAll("[data-scene-clear]")];
    const observer = new ResizeObserver(() => {
      const { left, top, width, height } = layer.getBoundingClientRect();
      if (width === 0) return;
      const placed = placeScene(
        width,
        height,
        marked
          .map((element) => element.getBoundingClientRect())
          .filter((box) => box.width > 1)
          .map((box) => ({
            left: box.left - left,
            top: box.top - top,
            right: box.right - left,
            bottom: box.bottom - top,
          })),
      );
      const next = { width, height, placed };
      setScene((now) => (JSON.stringify(now) === JSON.stringify(next) ? now : next));
    });
    for (const element of [layer, ...marked]) observer.observe(element);
    return () => {
      observer.disconnect();
    };
  });

  return (
    <div
      ref={root}
      aria-hidden
      data-scene
      className="@container absolute inset-0 -z-10 overflow-hidden lg:rounded-t-card"
    >
      {scene ? (
        scene.placed.map((part, i) => <Part key={`${part.part}-${String(i)}`} {...part} />)
      ) : (
        <Mountains />
      )}
      <Hill grass={grass} growing={growing} />
      {scene && grass > 0 && (
        <RidgeGrass width={scene.width} height={scene.height} days={grass} growing={growing} />
      )}
    </div>
  );
}

/** 홈's mountains and hill alone, as the server draws them and the skeleton keeps them. */
export function StillScene() {
  return (
    <div
      aria-hidden
      data-scene
      className="@container absolute inset-0 -z-10 overflow-hidden lg:rounded-t-card"
    >
      <Mountains />
      <Hill />
    </div>
  );
}

/** One part where `placeScene` puts it, drawn in a box of its own. */
function Part({ part, x, y, scale }: PlacedPart) {
  const { box, pivot, markup } = sceneParts[part];
  const [left, top, right, bottom] = box;
  const style: CSSProperties & Record<`--${string}`, string> = {
    left: x + left * scale,
    top: y + top * scale,
    width: (right - left) * scale,
    height: (bottom - top) * scale,
  };
  const period = periods[part];
  if (pivot && period) {
    style.transformOrigin = `${String((pivot[0] - left) * scale)}px ${String((pivot[1] - top) * scale)}px`;
    style["--scene-period"] = `${String(period)}s`;
  }
  return (
    <svg
      viewBox={`${String(left)} ${String(top)} ${String(right - left)} ${String(bottom - top)}`}
      data-part={part}
      className={`absolute overflow-visible ${pivot ? (drifts(part) ? "scene-cloud" : "scene-tree") : ""}`}
      style={style}
      dangerouslySetInnerHTML={{ __html: markup }}
    />
  );
}

/** The mountains at either foot, the frame as wide as `placeScene` scales it: 400 px, and two thirds of the sky from 600 to 900. */
function Mountains() {
  const frame = "absolute bottom-0 w-[clamp(400px,66.6667cqw,600px)] overflow-visible";
  const viewBox = `0 0 400 ${String(sceneFoot)}`;
  return (
    <>
      <svg
        viewBox={viewBox}
        className={`${frame} left-0`}
        dangerouslySetInnerHTML={{ __html: sceneParts["far-1"].markup + sceneParts.near.markup }}
      />
      <svg
        viewBox={viewBox}
        className={`${frame} right-0`}
        dangerouslySetInnerHTML={{ __html: sceneParts["far-2"].markup + sceneParts.mid.markup }}
      />
    </>
  );
}

/** The hill at the sky's foot: the ground rising to a crest at its centre, a quadratic curve. */
function Hill({ grass = 0, growing = false }: { grass?: number; growing?: boolean }) {
  const shade = grass > 0 ? meadowShade(1, grass, growing) : null;
  return (
    <svg
      viewBox="0 0 100 32"
      preserveAspectRatio="none"
      className={`absolute inset-x-0 bottom-0 h-8 w-full ${shade ? `fill-current ${shade.className}` : "fill-ground"}`}
      style={shade?.style}
    >
      {/* A quadratic's peak is half its control point's height. */}
      <path d="M0 32Q50-32 100 32Z" />
    </svg>
  );
}
