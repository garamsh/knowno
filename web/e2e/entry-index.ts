import type { Page } from "@playwright/test";

/**
 * Where [page] stands in its history. A dialog holds an entry while it is open (`useBackEntry`) and
 * drops it, by a back of the app's own, just after it leaves the page. `page.goBack` reads the
 * entry it stands on and then goes to the one before it by that entry's id, so a drop landing
 * between the two leaves it where it stands. A step that goes back after a dialog closed itself
 * therefore first waits for the index from before the dialog opened.
 */
export function entryIndex(page: Page): Promise<number | undefined> {
  return page.evaluate(() => window.navigation.currentEntry?.index);
}
