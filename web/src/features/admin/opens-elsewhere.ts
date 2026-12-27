import type { MouseEvent } from "react";

/** Whether [event] asks the browser to open a link in a new tab or window, which it is left to do. */
export function opensElsewhere(event: MouseEvent): boolean {
  return event.metaKey || event.ctrlKey || event.shiftKey || event.altKey;
}
