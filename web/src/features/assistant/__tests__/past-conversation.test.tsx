import { act, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { AssistantChat } from "../components/assistant-chat";
import { PastConversationSection } from "../components/past-conversation-section";
import {
  type AssistantTurn,
  loadConversation,
  type ShownProposal,
  storeConversation,
  type Turn,
} from "../conversation";
import { jobPollMs } from "../use-assistant-chat";
import { fakeClient, owner } from "./fake-client";

import { testRouter } from "@/testing/router";

const added = { deck: { id: "d0", name: "Done" }, count: 1, skipped: 0, refused: 0 };

const shown = (id: string, name: string, more: Partial<ShownProposal> = {}): ShownProposal => ({
  proposal: {
    id,
    kind: "cards",
    deck: { id: null, name },
    groups: [
      {
        id: "g1",
        title: `${name} 묶음`,
        format: "text",
        cards: [{ id: `${id}-c1`, card: { front: name, back: "뜻" } }],
      },
    ],
  },
  checked: { g1: [`${id}-c1`] },
  added: null,
  ...more,
});

const reply = (id: string, turn: Partial<AssistantTurn>): AssistantTurn => ({
  role: "assistant",
  id,
  text: "",
  citations: [],
  proposals: [],
  choice: null,
  job: null,
  interim: null,
  ending: "ok",
  ...turn,
});

/**
 * A conversation kept from while the chat was offered: a proposal added, one shown and then shown
 * again, a job still reading, and a question under a reply that failed.
 */
const turns: Turn[] = [
  { role: "user", id: "u1", text: "만들어 줘", photos: [], auto: false },
  reply("a1", {
    text: "둘이에요",
    proposals: [shown("p0", "Done", { added }), shown("p1", "첫째")],
  }),
  reply("a2", { text: "다시 했어요", proposals: [shown("p1", "첫째")] }),
  reply("a3", {
    text: "하나 더요",
    proposals: [shown("p2", "둘째")],
    job: { id: "j1", photos: 3, finished: 1, state: "running" },
  }),
  reply("a4", {
    text: "형식은요?",
    choice: { prompt: "형식", options: ["표"] },
    ending: "model_error",
  }),
];

const open = (client = fakeClient([]).client) =>
  render(<AssistantChat owner={owner} allowance={null} client={client} past />);

beforeEach(() => {
  window.localStorage.clear();
  window.sessionStorage.clear();
  storeConversation({ turns, draft: "쓰던 말" }, owner);
});
afterEach(() => {
  vi.useRealTimers();
});

describe("지난 대화", () => {
  it("shows what was said and offers nothing that sends a message", async () => {
    vi.useFakeTimers();
    const { client, requests, asked } = fakeClient([], undefined, {
      polls: [{ kind: "polled", progress: { id: "j1", photos: 3, finished: 3, state: "done" } }],
    });
    open(client);
    expect(screen.getByRole("heading", { name: "지난 대화" })).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "뒤로" })).toHaveAttribute("href", "/account");
    expect(screen.getByText("만들어 줘")).toBeInTheDocument();
    expect(screen.getByText("형식")).toBeInTheDocument();
    expect(screen.queryByRole("textbox")).not.toBeInTheDocument();
    for (const name of ["보내기", "표", "다시 시도", "다른 형식으로", "읽기 취소"])
      expect(screen.queryByRole("button", { name })).not.toBeInTheDocument();

    // The job is not asked after, whose answer would send a message.
    await act(async () => {
      await vi.advanceTimersByTimeAsync(jobPollMs * 2);
    });
    expect(asked).toEqual([]);
    expect(requests).toEqual([]);
  });

  it("adds the cards left of each proposal in its last showing, and says by it why one failed", async () => {
    const { client, commits } = fakeClient([]);
    const answer = client.commit.bind(client);
    client.commit = () => Promise.resolve({ kind: "failed", message: "못했어요" });
    open(client);
    const [first] = screen.getAllByRole("button", { name: "1장 추가" });
    // One for each proposal not added: the one shown again counts once.
    expect(screen.getAllByRole("button", { name: "1장 추가" })).toHaveLength(2);
    expect(screen.getAllByRole("checkbox", { name: /묶음 모두 선택$/ })).toHaveLength(2);
    if (!first) throw new Error("no proposal to add");
    await userEvent.click(first);
    const alert = screen.getByRole("alert");
    expect(alert).toHaveTextContent("못했어요");
    expect(alert.parentElement).toContainElement(first);

    client.commit = answer;
    await userEvent.click(first);
    await userEvent.click(screen.getByRole("button", { name: "1장 추가" }));
    expect(commits).toHaveLength(2);
    expect(screen.queryByRole("button", { name: "1장 추가" })).not.toBeInTheDocument();
    // Beside the one added before.
    expect(screen.getAllByRole("link", { name: /카드 \d장/ })).toHaveLength(3);
  });

  it("leads back to 설정 once cleared, and keeps nothing", async () => {
    open();
    await userEvent.click(screen.getByRole("button", { name: "대화 메뉴" }));
    await userEvent.click(screen.getByRole("menuitem", { name: "대화 지우기" }));
    expect(testRouter.replace).not.toHaveBeenCalled();
    await userEvent.click(
      within(screen.getByRole("dialog")).getByRole("button", { name: "지우기" }),
    );
    await waitFor(() => {
      expect(testRouter.replace).toHaveBeenCalledWith("/account");
    });
    expect(loadConversation(owner)).toEqual({ turns: [], draft: "" });
    expect(screen.getByText("지난 대화가 없어요.")).toBeInTheDocument();
  });
});

describe("설정's way to 지난 대화", () => {
  it("is there for the account whose conversation this browser keeps, and for no other", () => {
    const { rerender } = render(<PastConversationSection owner={owner} />);
    expect(screen.getByRole("link", { name: "지난 대화" })).toHaveAttribute(
      "href",
      "/account/conversation",
    );
    rerender(<PastConversationSection owner="user-bob" />);
    expect(screen.queryByRole("link")).not.toBeInTheDocument();
  });

  it("is not there where nothing was said", () => {
    storeConversation({ turns: [], draft: "쓰던 말" }, owner);
    render(<PastConversationSection owner={owner} />);
    expect(screen.queryByRole("link")).not.toBeInTheDocument();
  });
});
