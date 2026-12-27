"use client";

import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from "react";

// A screen's own state in its address's query, so a reload, a shared link and the back button come
// to the same screen. It is written through `history`, which Next.js keeps its router in step with,
// so the server is not asked again.

/**
 * How long typing rests before the address follows it. Browsers limit how often a page may write
 * its history: past the limit Safari throws and Chrome drops the write.
 */
export const typingRestMs = 300;

const listeners = new Set<() => void>();

function subscribe(listener: () => void) {
  listeners.add(listener);
  window.addEventListener("popstate", listener);
  return () => {
    listeners.delete(listener);
    window.removeEventListener("popstate", listener);
  };
}

/** The value of [name] in the address, or "" where it holds none. */
function read(name: string): string {
  return new URLSearchParams(window.location.search).get(name) ?? "";
}

/**
 * Puts [value] under [name] in the current history entry's address, or takes [name] out for "";
 * with [push], in a new entry of its own.
 */
function write(name: string, value: string, push = false): void {
  const address = new URL(window.location.href);
  if (value) address.searchParams.set(name, value);
  else address.searchParams.delete(name);
  if (address.href === window.location.href) return;
  if (push) window.history.pushState(null, "", address);
  else window.history.replaceState(null, "", address);
  for (const listener of listeners) listener();
}

function useRead(name: string): string {
  return useSyncExternalStore(
    subscribe,
    () => read(name),
    // The server renders the screen without it; the browser reads it once the page is hydrated.
    () => "",
  );
}

/**
 * A text typed a little at a time, a search or a filter, kept under [name] in the address without
 * a history entry: the text, its setter, and a flush. The screen holds the text and the address
 * follows once typing rests for [typingRestMs], or at the flush, which the field calls as it loses
 * focus, so that a click leaving it finds the address written. A back, or leaving the screen,
 * drops a write not yet made, and a text the address arrives with replaces the one held.
 */
export function useAddressValue(name: string): [string, (value: string) => void, () => void] {
  const address = useRead(name);
  const [text, setText] = useState(address);
  const [seen, setSeen] = useState(address);
  if (address !== seen) {
    setSeen(address);
    setText(address);
  }
  const pending = useRef<{ timer: number; run: () => void } | null>(null);
  const cancel = useCallback(() => {
    window.clearTimeout(pending.current?.timer);
    pending.current = null;
  }, []);
  const set = useCallback(
    (next: string) => {
      setText(next);
      cancel();
      const path = window.location.pathname;
      const run = () => {
        cancel();
        // Another screen's address is left alone.
        if (window.location.pathname === path) write(name, next);
      };
      pending.current = { timer: window.setTimeout(run, typingRestMs), run };
    },
    [name, cancel],
  );
  const flush = useCallback(() => {
    pending.current?.run();
  }, []);
  useEffect(() => {
    const listener = () => {
      cancel();
      setText(read(name));
    };
    window.addEventListener("popstate", listener);
    return () => {
      window.removeEventListener("popstate", listener);
      cancel();
    };
  }, [name, cancel]);
  return [text, set, flush];
}

/**
 * Which of [choices] is shown, under [name] in the address, and its setter, for a view that changes
 * what the screen holds: each choice made is a history entry, so the back returns to the one before
 * it. [fallback] is shown, and left out of the address, where it holds none of them.
 */
export function useAddressChoice<Choice extends string>(
  name: string,
  choices: readonly Choice[],
  fallback: Choice,
): [Choice, (choice: Choice) => void] {
  const value = useRead(name);
  const choice = choices.find((candidate) => candidate === value) ?? fallback;
  const choose = useCallback(
    (next: Choice) => {
      write(name, next === fallback ? "" : next, true);
    },
    [name, fallback],
  );
  return [choice, choose];
}

/**
 * Takes [name] out of the address when the screen arrives with it and hands [open] what it held,
 * for what [open] puts up to push its own history entry over an address without it, so closing it
 * leaves [name] behind. Nothing is taken while [busy].
 */
function useArrival(name: string, open: (value: string) => void, busy = false): void {
  const value = useRead(name);
  useEffect(() => {
    if (busy || !value) return;
    write(name, "");
    open(value);
  });
}

/**
 * Calls [open] once when the screen arrives with `#name` in its address, and takes it out, for a
 * link that opens something on arrival. It is the fragment and not the query because Next.js keeps
 * the query a page was read with in its router's tree: taken out with `history`, it left that tree
 * apart from the address, two backs in a row then each found the server's answer mismatched, and
 * the router loaded the page they stood on again, over the one a save had just opened.
 */
export function useFragmentArrival(name: string, open: () => void): void {
  const arrived = useSyncExternalStore(
    subscribe,
    () => window.location.hash === `#${name}`,
    () => false,
  );
  useEffect(() => {
    if (!arrived) return;
    const address = new URL(window.location.href);
    address.hash = "";
    window.history.replaceState(null, "", address);
    for (const listener of listeners) listener();
    open();
  });
}

/** Does on this screen what arriving with `#name` does ([useFragmentArrival]). */
export function arriveAt(name: string): void {
  const address = new URL(window.location.href);
  address.hash = name;
  window.history.replaceState(null, "", address);
  for (const listener of listeners) listener();
}

/**
 * The item of [items] open over the screen, its opener and its closer, with its id under [name] in
 * the address. The dialog that draws it holds the history entry (`useBackEntry`), and the id is
 * written on that entry, so the browser's back closes it and leaves the screen's own address. An
 * address naming no item of [items] opens nothing.
 */
export function useAddressItem<Item extends { id: string }>(
  name: string,
  items: readonly Item[],
): [Item | null, (item: Item) => void, () => void] {
  const [open, setOpen] = useState<Item | null>(null);
  useArrival(
    name,
    (id) => {
      const item = items.find((candidate) => candidate.id === id);
      if (item) setOpen(item);
    },
    open !== null,
  );
  // After the dialog's effects, which push its entry; and again after a back it stayed through,
  // asking first, on the entry it pushed anew. That write waits for every popstate listener: a
  // browser draws between two of them, and one made then would name the item on the entry the back
  // arrived at, which closing the dialog returns to.
  useEffect(() => {
    if (!open) return;
    write(name, open.id);
    let timer: number | undefined;
    const again = () => {
      timer = window.setTimeout(() => {
        write(name, open.id);
      });
    };
    window.addEventListener("popstate", again);
    return () => {
      window.removeEventListener("popstate", again);
      window.clearTimeout(timer);
    };
  }, [name, open]);
  const close = useCallback(() => {
    write(name, "");
    setOpen(null);
  }, [name]);
  return [open, setOpen, close];
}
