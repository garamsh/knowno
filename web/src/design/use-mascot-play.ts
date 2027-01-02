import { type RefObject, useEffect, useRef } from "react";

import { type MascotPlayer, type Point, MascotPlay } from "./mascot-play";

/** Draws [play]'s pose on [mascot], a drawing `playingDrawings` holds, through the names globals.css moves it by. */
function draw(mascot: Element, play: MascotPlay): void {
  if (!(mascot instanceof SVGElement)) return;
  const { mood, width, height, lean, rise, left, right, face } = play.pose;
  const set = (element: Element | undefined, name: string, value: string) => {
    if (element instanceof SVGElement) element.style.setProperty(name, value);
  };
  mascot.dataset.mood = mood;
  set(mascot, "--play-width", String(width));
  set(mascot, "--play-height", String(height));
  set(mascot, "--play-lean", `${String(-lean)}deg`);
  set(mascot, "--play-rise", `${String(rise)}px`);
  set(mascot, "--play-face-x", `${String(face.x)}px`);
  set(mascot, "--play-face-y", `${String(face.y)}px`);
  const eyes = mascot.querySelectorAll(".eye");
  for (const [index, look] of [left, right].entries()) {
    set(eyes[index], "--look-x", `${String(look.x)}px`);
    set(eyes[index], "--look-y", `${String(look.y)}px`);
  }
}

/** Takes what [draw] set off [mascot], so what is drawn in it next stands as it is. */
function clear(mascot: Element): void {
  if (!(mascot instanceof SVGElement)) return;
  delete mascot.dataset.mood;
  for (const name of ["width", "height", "lean", "rise", "face-x", "face-y"]) {
    mascot.style.removeProperty(`--play-${name}`);
  }
}

/**
 * While there is a [player], moves [mascot] as it is played with (ADR 0391): it gives under a
 * pointer that presses it and answers a tap, and, where it [watches], looks at the pointer
 * anywhere on the page. It only watches the pointers, so a click or a scroll goes to whatever is
 * under them all the same, and it asks for frames only until its springs have settled. Nothing
 * open over the page, a modal dialog, is played through.
 */
export function useMascotPlay(
  mascot: Element | null,
  player: MascotPlayer | null,
  watches: boolean,
): RefObject<MascotPlay | null> {
  const playing = useRef<MascotPlay | null>(null);
  useEffect(() => {
    if (!mascot || !player) return;
    const play = new MascotPlay(player);
    mascot.setAttribute("data-mood", "still");
    playing.current = play;
    let frame: number | null = null;
    let last = 0;
    const next = (now: number) => {
      play.step((now - last) / 1000);
      last = now;
      draw(mascot, play);
      frame = play.settled ? null : requestAnimationFrame(next);
    };
    const run = () => {
      if (frame !== null) return;
      last = performance.now();
      frame = requestAnimationFrame(next);
    };
    const onDrawing = (event: PointerEvent): Point => {
      const box = mascot.getBoundingClientRect();
      const scale = 1024 / box.width;
      return { x: (event.clientX - box.left) * scale, y: (event.clientY - box.top) * scale };
    };
    const covered = () => document.querySelector("dialog[open]") !== null;
    const follow = (event: PointerEvent) => {
      // One too small to show where it looks follows only a pointer that presses it.
      if (covered() || !(watches || play.isPressed)) return;
      play.follow(onDrawing(event));
      run();
    };
    const press = (event: PointerEvent) => {
      if (covered()) return;
      const on = event.target instanceof Node && mascot.contains(event.target);
      if (on) play.press(onDrawing(event));
      else if (watches) play.follow(onDrawing(event));
      else return;
      run();
    };
    const lift = () => {
      play.release();
      if (!play.settled) run();
    };
    const taken = () => {
      play.release(false);
      if (!play.settled) run();
    };
    const options = { passive: true };
    window.addEventListener("pointermove", follow, options);
    window.addEventListener("pointerdown", press, options);
    window.addEventListener("pointerup", lift, options);
    window.addEventListener("pointercancel", taken, options);
    return () => {
      window.removeEventListener("pointermove", follow);
      window.removeEventListener("pointerdown", press);
      window.removeEventListener("pointerup", lift);
      window.removeEventListener("pointercancel", taken);
      if (frame !== null) cancelAnimationFrame(frame);
      playing.current = null;
      clear(mascot);
    };
  }, [mascot, player, watches]);
  return playing;
}
