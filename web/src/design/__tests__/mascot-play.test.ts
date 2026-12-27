// @vitest-environment node
import { readFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vitest";

import { MascotPlay, type MascotPlayPose, type Point } from "../mascot-play";

type Step =
  | { follow: [number, number] }
  | { press: [number, number] }
  | { release: "lifted" | "taken away" }
  | {
      /** How many frames of a 60th of a second pass, and the pose after them. */
      frames: number;
      pose: {
        [part in keyof MascotPlayPose]: MascotPlayPose[part] extends Point
          ? [number, number]
          : MascotPlayPose[part];
      };
    };

const cases = JSON.parse(
  readFileSync(
    path.resolve(import.meta.dirname, "../../../../supabase/fixtures/mascot-play/play.json"),
    "utf8",
  ),
) as { name: string; steps: Step[] }[];

describe("the mascot played with", () => {
  // supabase/fixtures/mascot-play/play.json, which app/test/design/mascot_play_test.dart reads too.
  it.each(cases)("$name", ({ steps }) => {
    const play = new MascotPlay();
    for (const step of steps) {
      if ("follow" in step) play.follow({ x: step.follow[0], y: step.follow[1] });
      else if ("press" in step) play.press({ x: step.press[0], y: step.press[1] });
      else if ("release" in step) play.release(step.release === "lifted");
      else {
        for (let frame = 0; frame < step.frames; frame += 1) play.step(1 / 60);
        const { mood, left, right, face, ...rest } = play.pose;
        expect(mood).toBe(step.pose.mood);
        const { width, height, lean, rise } = step.pose;
        for (const [name, value] of Object.entries({ width, height, lean, rise })) {
          expect(rest[name as keyof typeof rest], name).toBeCloseTo(value, 2);
        }
        for (const [point, [x, y]] of [
          [left, step.pose.left],
          [right, step.pose.right],
          [face, step.pose.face],
        ] as const) {
          expect(point.x).toBeCloseTo(x, 2);
          expect(point.y).toBeCloseTo(y, 2);
        }
      }
    }
  });

  it("is settled only once nothing moves it any more", () => {
    const play = new MascotPlay();
    expect(play.settled).toBe(true);
    play.press({ x: 512, y: 500 });
    play.release();
    play.step(1 / 60);
    expect(play.settled).toBe(false);
    for (let frame = 0; frame < 60 * 6; frame += 1) play.step(1 / 60);
    expect(play.settled).toBe(true);
  });
});
