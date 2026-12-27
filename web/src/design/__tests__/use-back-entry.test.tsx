import { act, render } from "@testing-library/react";
import { expect, it, vi } from "vitest";

import { useBackEntry } from "../use-back-entry";

function Open() {
  useBackEntry(() => undefined);
  return null;
}

it("moves the browser nowhere when a dialog closes with its page already left", async () => {
  window.history.pushState(null, "", "/one");
  const view = render(<Open />);
  // Where a back over several entries lands before the dialog's page is put away.
  window.history.pushState(null, "", "/two");
  const go = vi.spyOn(window.history, "go");

  view.unmount();
  await act(() => new Promise((done) => setTimeout(done, 20)));

  expect(go).not.toHaveBeenCalled();
  expect(window.location.pathname).toBe("/two");
  go.mockRestore();
});
