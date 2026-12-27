import { render, waitFor } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { ClaimConversation, SignedOutConversation } from "../components/conversation-owner";
import { loadConversation, storeConversation } from "../conversation";
import { owner } from "./fake-client";

const storageKey = "knowno.assistant";
const scrollKey = "knowno.assistant.scroll";
const other = "user-bob";

vi.mock("../actions", () => ({ ownsDecks: vi.fn() }));

const unclaimedKey = "knowno.assistant.unclaimed";

const kept = () => window.localStorage.getItem(storageKey);

beforeEach(() => {
  window.localStorage.clear();
  window.sessionStorage.clear();
  window.sessionStorage.setItem(scrollKey, "120");
  storeConversation({ turns: [], draft: "쓰던 말" }, owner);
});

describe("the account a kept conversation belongs to", () => {
  it("reads it, and another account reads none and forgets it on signing in", () => {
    expect(loadConversation(owner).draft).toBe("쓰던 말");
    expect(loadConversation(other).draft).toBe("");

    render(<ClaimConversation owner={other} />);
    expect(kept()).toBeNull();
    expect(window.sessionStorage.getItem(scrollKey)).toBeNull();
  });

  it("finds it again on signing in after a session that ended", () => {
    render(<ClaimConversation owner={owner} />);
    expect(loadConversation(owner).draft).toBe("쓰던 말");
    expect(window.sessionStorage.getItem(scrollKey)).toBe("120");
  });

  it("loses it, and the list's place, once signed out", () => {
    render(<SignedOutConversation left />);
    expect(kept()).toBeNull();
    expect(window.localStorage.getItem(unclaimedKey)).toBeNull();
    expect(window.sessionStorage.getItem(scrollKey)).toBeNull();
  });

  it("keeps it where the session ended by itself", () => {
    render(<SignedOutConversation left={false} />);
    expect(loadConversation(owner).draft).toBe("쓰던 말");
  });
});

describe("a conversation stored with no account named", () => {
  const deckId = "0b7e4a52-0000-4000-8000-000000000001";
  const unnamed = (turns: object[] = []) => {
    const text = JSON.stringify({ version: 1, draft: "예전 말", turns });
    window.localStorage.setItem(storageKey, text);
    return text;
  };
  const fromNote = [{ role: "context", id: "c", deckId, name: "영단어" }];
  const setAside = () => {
    const text = window.localStorage.getItem(unclaimedKey);
    return text === null ? [] : (JSON.parse(text) as unknown[]);
  };

  it("is read as no one's, then as the account's signed in where it names no note", async () => {
    unnamed();
    expect(loadConversation(owner).draft).toBe("");
    const ownsDecks = vi.fn();
    render(<ClaimConversation owner={owner} ownsDecks={ownsDecks} />);
    await waitFor(() => {
      expect(loadConversation(owner).draft).toBe("예전 말");
    });
    expect(loadConversation(other).draft).toBe("");
    expect(ownsDecks).not.toHaveBeenCalled();
  });

  it.each([
    ["is the account's where its notes are", true, "예전 말", 0],
    ["is set aside whole where a note is another account's", false, "", 1],
  ])("%s", async (_, owns, draft, aside) => {
    const text = unnamed(fromNote);
    const ownsDecks = vi.fn(() => Promise.resolve(owns));
    render(<ClaimConversation owner={owner} ownsDecks={ownsDecks} />);
    await waitFor(() => {
      expect(kept()).not.toBe(text);
    });
    expect(ownsDecks).toHaveBeenCalledWith([deckId]);
    expect(loadConversation(owner).draft).toBe(draft);
    expect(setAside()).toEqual(aside === 0 ? [] : [text]);
  });

  it("waits where its notes cannot be read", async () => {
    const text = unnamed(fromNote);
    const ownsDecks = vi.fn(() => Promise.resolve(null));
    render(<ClaimConversation owner={owner} ownsDecks={ownsDecks} />);
    await waitFor(() => {
      expect(ownsDecks).toHaveBeenCalled();
    });
    await Promise.resolve();
    expect(kept()).toBe(text);
    expect(loadConversation(owner).draft).toBe("");
  });

  it.each([true, false])(
    "is set aside, never deleted, where no account is signed in (signed out here: %s)",
    (left) => {
      const text = unnamed();
      render(<SignedOutConversation left={left} />);
      expect(kept()).toBeNull();
      expect(setAside()).toEqual([text]);
    },
  );

  it("is set aside beside those before it when a new conversation begins, and not by an empty one", () => {
    const first = unnamed();
    storeConversation({ turns: [], draft: "" }, owner);
    expect(kept()).toBe(first);
    storeConversation({ turns: [], draft: "새 말" }, owner);
    expect(loadConversation(owner).draft).toBe("새 말");
    const second = unnamed(fromNote);
    storeConversation({ turns: [], draft: "또 새 말" }, owner);
    expect(setAside()).toEqual([first, second]);
  });
});
