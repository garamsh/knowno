import { type RefObject, useEffect, useRef } from "react";

import { type Point, MascotPlay } from "./mascot-play";

/** Draws [play]'s pose on [mascot], the drawing `playingDrawing` holds, through the names globals.css moves it by. */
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

/**
 * While [plays], moves [mascot] as it is played with (ADR 0341): it looks at the pointer anywhere
 * on the page, gives under one that presses it, and answers a tap. It only watches the pointers,
 * so a click or a scroll goes to whatever is under them all the same, and it asks for frames only
 * until its springs have settled. Nothing open over the page, a modal dialog, is played through.
 */
export function useMascotPlay(
  mascot: Element | null,
  plays: boolean,
): RefObject<MascotPlay | null> {
  const playing = useRef<MascotPlay | null>(null);
  useEffect(() => {
    if (!mascot || !plays) return;
    const play = new MascotPlay();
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
      if (covered()) return;
      play.follow(onDrawing(event));
      run();
    };
    const press = (event: PointerEvent) => {
      if (covered()) return;
      const on = event.target instanceof Node && mascot.contains(event.target);
      if (on) play.press(onDrawing(event));
      else play.follow(onDrawing(event));
      run();
    };
    const lift = () => {
      play.release();
    };
    const taken = () => {
      play.release(false);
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
    };
  }, [mascot, plays]);
  return playing;
}
