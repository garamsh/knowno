"use client";

import { useCallback, useEffect, useState, useSyncExternalStore } from "react";

// A screen's own state in its address's query, so a reload, a shared link and the back button come
// to the same screen. It is written through `history`, which Next.js keeps its router in step with,
// so the server is not asked again.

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
 * The text under [name] in the address, and its setter, for a value that changes a little at a
 * time, a search or a filter: it adds no history entry.
 */
export function useAddressValue(name: string): [string, (value: string) => void] {
  const value = useRead(name);
  const set = useCallback(
    (next: string) => {
      write(name, next);
    },
    [name],
  );
  return [value, set];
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
export function useArrival(name: string, open: (value: string) => void, busy = false): void {
  const value = useRead(name);
  useEffect(() => {
    if (busy || !value) return;
    write(name, "");
    open(value);
  });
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
  const value = useRead(name);
  useArrival(
    name,
    (id) => {
      const item = items.find((candidate) => candidate.id === id);
      if (item) setOpen(item);
    },
    open !== null,
  );
  // After the dialog's effects, which push its entry; and again after a back it stayed through,
  // asking first, on the entry it pushed anew.
  useEffect(() => {
    if (open) write(name, open.id);
  }, [name, open, value]);
  const close = useCallback(() => {
    write(name, "");
    setOpen(null);
  }, [name]);
  return [open, setOpen, close];
}
