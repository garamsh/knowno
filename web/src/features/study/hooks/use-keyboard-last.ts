import { type RefObject, useEffect, useRef } from "react";

/** Whether the last thing the user did to the page was a key press, not a click or a touch. */
export function useKeyboardLast(): RefObject<boolean> {
  const keyboard = useRef(false);
  useEffect(() => {
    const key = () => {
      keyboard.current = true;
    };
    const pointer = () => {
      keyboard.current = false;
    };
    // Captured, so it is set before the press is acted on.
    window.addEventListener("keydown", key, true);
    window.addEventListener("pointerdown", pointer, true);
    return () => {
      window.removeEventListener("keydown", key, true);
      window.removeEventListener("pointerdown", pointer, true);
    };
  }, []);
  return keyboard;
}
