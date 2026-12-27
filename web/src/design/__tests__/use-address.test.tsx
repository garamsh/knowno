import { act, cleanup, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { useBackEntry } from "../use-back-entry";
import {
  typingRestMs,
  useAddressChoice,
  useAddressItem,
  useAddressValue,
  useFragmentArrival,
} from "../use-address";

const items = [{ id: "a" }, { id: "b" }];

/** A dialog that holds a history entry, and on a back closes, or stays where [keeps] says so. */
function Dialog({ id, keeps, close }: { id: string; keeps: boolean; close: () => void }) {
  useBackEntry(() => {
    if (!keeps) close();
  });
  return (
    <div role="dialog" aria-label={id}>
      <button type="button" onClick={close}>
        닫기
      </button>
    </div>
  );
}

function Screen({ keeps = false }: { keeps?: boolean }) {
  const [search, setSearch, writeSearch] = useAddressValue("q");
  const [open, show, close] = useAddressItem("item", items);
  return (
    <>
      <input
        aria-label="검색"
        value={search}
        onChange={(event) => {
          setSearch(event.target.value);
        }}
        onBlur={writeSearch}
      />
      {items.map((item) => (
        <button
          key={item.id}
          type="button"
          onClick={() => {
            show(item);
          }}
        >
          {item.id}
        </button>
      ))}
      {open && <Dialog id={open.id} keeps={keeps} close={close} />}
    </>
  );
}

const address = () => `${window.location.pathname}${window.location.search}`;

/** The browser's back, resolved once its popstate has been answered. */
async function back() {
  await act(async () => {
    const popped = new Promise((done) => {
      window.addEventListener("popstate", done, { once: true });
    });
    window.history.back();
    await popped;
  });
}

/** A reload: the screen drawn anew at the address it stands at. */
function reload() {
  cleanup();
  render(<Screen />);
}

const dialog = () => screen.queryByRole("dialog")?.getAttribute("aria-label") ?? null;
const field = () => screen.getByRole("textbox", { name: "검색" });
/** Past the rest after which the address follows typing. */
const rest = () => act(() => new Promise((done) => setTimeout(done, typingRestMs + 50)));

describe("a screen's state in its address", () => {
  beforeEach(() => {
    window.history.pushState(null, "", "/screen");
  });

  it("keeps a search in the address without a history entry, and a reload comes to it", async () => {
    const user = userEvent.setup();
    render(<Screen />);
    const entries = window.history.length;

    await user.type(field(), "카드");
    await waitFor(() => {
      expect(address()).toBe(`/screen?q=${encodeURIComponent("카드")}`);
    });
    expect(window.history.length).toBe(entries);

    reload();
    expect(field()).toHaveValue("카드");

    await user.clear(field());
    await waitFor(() => {
      expect(address()).toBe("/screen");
    });
  });

  it("keeps every character typed quickly, and writes the address a few times only", async () => {
    const user = userEvent.setup();
    render(<Screen />);
    const writes = vi.spyOn(window.history, "replaceState");
    const typed = "a search typed far faster than a browser lets a page write its history";

    await user.type(field(), typed);
    expect(field()).toHaveValue(typed);
    await rest();
    expect(new URLSearchParams(window.location.search).get("q")).toBe(typed);
    expect(writes.mock.calls.length).toBeLessThan(5);
    writes.mockRestore();
  });

  it("leaves another screen's address alone once that screen is shown", async () => {
    const user = userEvent.setup();
    render(<Screen />);
    await user.type(field(), "x");
    window.history.pushState(null, "", "/other");

    await rest();
    expect(address()).toBe("/other");
  });

  it("takes what a back arrives at into the field, and drops what was not yet written", async () => {
    const user = userEvent.setup();
    window.history.replaceState(null, "", "/screen?q=old");
    window.history.pushState(null, "", "/screen?q=new");
    render(<Screen />);
    await user.type(field(), "er");

    await back();
    expect(field()).toHaveValue("old");
    await rest();
    expect(address()).toBe("/screen?q=old");
  });

  it("names the open item in the address, which a back closes to the screen's own", async () => {
    const user = userEvent.setup();
    render(<Screen />);
    await user.type(field(), "x");

    await user.click(screen.getByRole("button", { name: "b" }));
    expect(address()).toBe("/screen?q=x&item=b");

    await back();
    expect(dialog()).toBeNull();
    expect(address()).toBe("/screen?q=x");
    expect(field()).toHaveValue("x");
  });

  it("opens the item again on a reload, and a back from it stays on the screen", async () => {
    const user = userEvent.setup();
    render(<Screen />);
    await user.click(screen.getByRole("button", { name: "a" }));

    reload();
    expect(dialog()).toBe("a");
    expect(address()).toBe("/screen?item=a");

    await back();
    expect(dialog()).toBeNull();
    expect(address()).toBe("/screen");
  });

  it("leaves the item out of the address once its own button closes it", async () => {
    const user = userEvent.setup();
    window.history.replaceState(null, "", "/screen?item=a");
    render(<Screen />);

    await user.click(screen.getByRole("button", { name: "닫기" }));
    await act(() => new Promise((done) => setTimeout(done, 20)));
    expect(dialog()).toBeNull();
    expect(address()).toBe("/screen");
  });

  it("keeps the item in the address when its dialog stays through a back", async () => {
    const user = userEvent.setup();
    render(<Screen keeps />);
    await user.click(screen.getByRole("button", { name: "a" }));

    await back();
    expect(dialog()).toBe("a");
    await waitFor(() => {
      expect(address()).toBe("/screen?item=a");
    });
  });

  it("opens nothing for an address naming no item", () => {
    window.history.replaceState(null, "", "/screen?item=other");
    render(<Screen />);
    expect(dialog()).toBeNull();
    expect(address()).toBe("/screen");
  });

  it("opens once on arrival with its fragment and takes the fragment out of the address", () => {
    let opened = 0;
    function Arrival() {
      useFragmentArrival("adding", () => {
        opened += 1;
      });
      return null;
    }
    window.history.replaceState(null, "", "/screen?q=a#adding");
    const view = render(<Arrival />);
    view.rerender(<Arrival />);
    expect(opened).toBe(1);
    expect(window.location.hash).toBe("");
    expect(window.location.search).toBe("?q=a");
  });
});

function Views() {
  const [view, choose] = useAddressChoice("view", ["list", "grid"], "list");
  return (
    <button
      type="button"
      onClick={() => {
        choose(view === "list" ? "grid" : "list");
      }}
    >
      {view}
    </button>
  );
}

describe("a view chosen on a screen", () => {
  beforeEach(() => {
    window.history.pushState(null, "", "/screen");
  });

  it("is a history entry, which a back returns from, and a reload comes to it", async () => {
    render(<Views />);
    const length = window.history.length;
    await userEvent.setup().click(screen.getByRole("button", { name: "list" }));
    expect(address()).toBe("/screen?view=grid");
    expect(window.history.length).toBe(length + 1);
    cleanup();
    render(<Views />);
    expect(screen.getByRole("button", { name: "grid" })).toBeInTheDocument();
    await back();
    expect(address()).toBe("/screen");
    expect(screen.getByRole("button", { name: "list" })).toBeInTheDocument();
  });

  it("is the first one where the address names none of them", () => {
    window.history.replaceState(null, "", "/screen?view=map");
    render(<Views />);
    expect(screen.getByRole("button", { name: "list" })).toBeInTheDocument();
  });
});
