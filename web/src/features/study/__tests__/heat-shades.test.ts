// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

// The 분석 page's heatmap steps against the tokens of src/styles/globals.css in each theme: every
// two adjacent steps 1.3:1 apart in lightness (ADR 0319).

const globalsCss = readFileSync(
  path.join(import.meta.dirname, "../../../styles/globals.css"),
  "utf8",
);

const themes = {
  light: /@theme \{([^}]*)\}/.exec(globalsCss)?.[1] ?? "",
  dark: /:root\[data-theme="dark"\] \{([^}]*--color[^}]*)\}/.exec(globalsCss)?.[1] ?? "",
};

function luminance(hex: string): number {
  const [r = 0, g = 0, b = 0] = [1, 3, 5].map((at) => {
    const channel = parseInt(hex.slice(at, at + 2), 16) / 255;
    return channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a: string, b: string): number {
  const [light = 0, dark = 0] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (light + 0.05) / (dark + 0.05);
}

describe("the heatmap's shades", () => {
  it.each(["light", "dark"] as const)("are 1.3:1 apart step by step in the %s theme", (theme) => {
    const steps = [0, 1, 2, 3].map(
      (step) =>
        new RegExp(`--color-heat-${String(step)}:\\s*(#[0-9a-f]{6})`).exec(themes[theme])?.[1] ??
        "",
    );
    expect(steps).not.toContain("");
    for (const [index, step] of steps.slice(1).entries()) {
      expect(contrast(steps[index] ?? step, step)).toBeGreaterThanOrEqual(1.3);
    }
  });
});
