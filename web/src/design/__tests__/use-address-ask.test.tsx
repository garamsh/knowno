import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { useState } from "react";
import { flushSync } from "react-dom";
import { expect, it } from "vitest";

import { useBackEntry } from "../use-back-entry";
import { useAddressItem } from "../use-address";

// A file of its own: the back entries' listener is added once in a module's life, and here the
// screen's has to come before it, as on a page that has opened no dialog yet.

const items = [{ id: "a" }];

/** A question over the dialog, which holds a history entry of its own. */
function Question({ discard, stay }: { discard: () => void; stay: () => void }) {
  useBackEntry(stay);
  return (
    <button type="button" onClick={discard}>
      버리기
    </button>
  );
}

/** A dialog that asks before a back closes it, as an editor with an unsaved edit does. */
function Editor({ close }: { close: () => void }) {
  const [asking, setAsking] = useState(false);
  useBackEntry(() => {
    setAsking(true);
  });
  return (
    <div role="dialog">
      {asking && (
        <Question
          discard={close}
          stay={() => {
            setAsking(false);
          }}
        />
      )}
    </div>
  );
}

function Screen() {
  const [open, show, close] = useAddressItem("item", items);
  return (
    <>
      <button
        type="button"
        onClick={() => {
          show({ id: "a" });
        }}
      >
        열기
      </button>
      {open && <Editor close={close} />}
    </>
  );
}

const address = () => `${window.location.pathname}${window.location.search}`;

const settle = () => act(() => new Promise((done) => setTimeout(done, 50)));

it("stays closed once discarded after a back that asked first", async () => {
  window.history.pushState(null, "", "/screen");
  render(<Screen />);
  // A browser draws what one popstate listener changed before it calls the next one; jsdom calls
  // them all first.
  const draw = () => {
    flushSync(() => undefined);
  };
  window.addEventListener("popstate", draw);
  const user = userEvent.setup();
  await user.click(screen.getByRole("button", { name: "열기" }));

  window.history.back();
  await settle();
  expect(address()).toBe("/screen?item=a");

  await user.click(screen.getByRole("button", { name: "버리기" }));
  await settle();
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(address()).toBe("/screen");
  window.removeEventListener("popstate", draw);
});
