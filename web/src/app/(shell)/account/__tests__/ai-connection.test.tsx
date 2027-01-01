import { act, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { http, HttpResponse } from "msw";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { AiConnections, ChatGptConnect, ClaudeByHand, ClaudeConnect } from "@/features/account";
import { supabaseUrl } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { render } from "@/testing/render";
import { testRouter } from "@/testing/router";
import { signedInCookies } from "@/testing/session";

const grantsUrl = `${supabaseUrl}/auth/v1/user/oauth/grants`;
const serverUrl = "https://api.knowno.app/functions/v1/mcp";
const listFailed = "연결 목록을 불러오지 못했어요";
const notYet = "아직 연결되지 않았어요. 마지막 연결까지 눌렀는지 봐 주세요";
const alreadyAdded = /이미 추가했다면 Claude의 플러그인 화면에서/;

/** What the sign-in server lists and cuts: [names] in order, their ids `client-1` and on. */
function grants(...names: string[]) {
  const held = names.map((name, index) => ({ id: `client-${String(index + 1)}`, name }));
  const state = { held, down: false, cutDown: false };
  server.use(
    http.get(grantsUrl, () =>
      state.down
        ? new HttpResponse(null, { status: 500 })
        : HttpResponse.json(
            state.held.map(({ id, name }) => ({
              client: { id, name, uri: "" },
              scopes: ["email"],
              granted_at: "2026-12-30T03:00:00Z",
            })),
          ),
    ),
    http.delete(grantsUrl, ({ request }) => {
      if (state.cutDown) return new HttpResponse(null, { status: 500 });
      const cut = new URL(request.url).searchParams.get("client_id");
      state.held = state.held.filter(({ id }) => id !== cut);
      return new HttpResponse(null, { status: 204 });
    }),
  );
  return state;
}

const list = (locked = false, noteNames = ["영어 단어", "한국사"]) =>
  render(() => <AiConnections locked={locked} noteNames={noteNames} />, {});

const comeBack = () =>
  act(async () => {
    window.dispatchEvent(new Event("focus"));
    await Promise.resolve();
  });

const wide = () => {
  vi.stubGlobal("matchMedia", () => ({
    matches: true,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  }));
};

beforeEach(async () => {
  for (const { name, value } of await signedInCookies()) document.cookie = `${name}=${value}`;
});

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("AI 연결's list", () => {
  it("offers each AI's page while nothing is connected", async () => {
    grants();
    await list();

    expect(await screen.findByRole("link", { name: /^Claude/ })).toHaveAttribute(
      "href",
      "/account/connect/claude",
    );
    expect(screen.getByRole("link", { name: /^ChatGPT/ })).toHaveAttribute(
      "href",
      "/account/connect/chatgpt",
    );
    expect(screen.queryByText(/이렇게 말해 보세요/)).not.toBeInTheDocument();
  });

  it("lists every grant by its own name, and what to say with the user's note names", async () => {
    grants("Claude", "Other App", "Other App");
    const user = userEvent.setup();
    await list();

    expect(await screen.findAllByRole("button", { name: "Other App 연결 끊기" })).toHaveLength(2);
    expect(screen.getByRole("button", { name: "Claude 연결 끊기" })).toBeVisible();
    expect(screen.getAllByText("12월 30일에 연결했어요")).toHaveLength(3);
    expect(screen.queryByRole("link", { name: /^Claude/ })).not.toBeInTheDocument();
    expect(screen.getByRole("link", { name: /^ChatGPT/ })).toBeVisible();

    await user.click(screen.getByRole("button", { name: "영어 단어 노트에 카드를 더해 줘 복사" }));

    expect(await navigator.clipboard.readText()).toBe("영어 단어 노트에 카드를 더해 줘");
    expect(screen.getByText("복사했어요")).toBeVisible();
    expect(
      screen.getByRole("button", { name: "한국사 노트에서 틀린 곳을 고쳐 줘 복사" }),
    ).toBeVisible();
  });

  it("names no note in what to say where there is none", async () => {
    grants("Claude");
    await list(false, []);

    expect(
      await screen.findByRole("button", { name: "이 내용으로 카드 만들어 줘 복사" }),
    ).toBeVisible();
    expect(screen.queryByRole("button", { name: /노트에/ })).not.toBeInTheDocument();
  });

  it("cuts a connection only after the confirmation, and drops it once the server has", async () => {
    const state = grants("Claude", "Other App");
    const user = userEvent.setup();
    await list();

    await user.click(await screen.findByRole("button", { name: "Claude 연결 끊기" }));
    const dialog = within(screen.getByRole("dialog"));
    expect(dialog.getByText("Claude의 커넥터에서도 알아몰라를 지워 주세요")).toBeVisible();
    expect(state.held).toHaveLength(2);
    await user.click(dialog.getByRole("button", { name: "연결 끊기" }));

    await waitFor(() => {
      expect(screen.queryByRole("button", { name: "Claude 연결 끊기" })).not.toBeInTheDocument();
    });
    expect(screen.getByRole("button", { name: "Other App 연결 끊기" })).toBeVisible();
  });

  it("keeps the row and says so where the cut fails", async () => {
    grants("Claude").cutDown = true;
    const user = userEvent.setup();
    await list();

    await user.click(await screen.findByRole("button", { name: "Claude 연결 끊기" }));
    await user.click(within(screen.getByRole("dialog")).getByRole("button", { name: "연결 끊기" }));

    expect(await screen.findByText("연결을 끊지 못했어요. 다시 시도해 주세요.")).toBeVisible();
    expect(screen.getByRole("button", { name: "Claude 연결 끊기" })).toBeVisible();
  });

  it("says the list could not be read rather than that nothing is connected, and reads again", async () => {
    const state = grants("Claude");
    state.down = true;
    const user = userEvent.setup();
    await list();

    expect(await screen.findByRole("alert")).toHaveTextContent(listFailed);
    expect(screen.queryByRole("link", { name: /^Claude/ })).not.toBeInTheDocument();
    state.down = false;
    await user.click(screen.getByRole("button", { name: /다시 시도/ }));

    expect(await screen.findByRole("button", { name: "Claude 연결 끊기" })).toBeVisible();
  });

  it("says 플러스 on choosing an AI where locked, with the way to 내 플랜", async () => {
    grants();
    const user = userEvent.setup();
    await list(true);

    await user.click(await screen.findByRole("button", { name: /^Claude/ }));

    const dialog = within(screen.getByRole("dialog", { name: "AI로 카드를 만들어 볼까요?" }));
    expect(dialog.getByRole("link", { name: "플러스 알아보기" })).toHaveAttribute(
      "href",
      "/account/plan",
    );
    // The hill with its flowers, as the phone's card has it.
    const flowers = '[data-meadow] [data-plant^="flower-"]';
    expect(screen.getByRole("dialog").querySelectorAll(flowers)).toHaveLength(2);
    expect(screen.queryByRole("link", { name: /^ChatGPT/ })).not.toBeInTheDocument();
  });

  it("still lists and cuts what was connected before 플러스 ended, with nothing to say", async () => {
    grants("Claude");
    await list(true);

    expect(await screen.findByRole("button", { name: "Claude 연결 끊기" })).toBeEnabled();
    expect(screen.queryByText(/이렇게 말해 보세요/)).not.toBeInTheDocument();
  });

  const justConnected = () =>
    render(
      () => (
        <AiConnections
          locked={false}
          noteNames={[]}
          fresh={{ ai: "Claude", clientId: "client-1" }}
        />
      ),
      {},
    );
  const linked = () => screen.queryByRole("heading", { name: "Claude와 연결됐어요" });

  const cut = async (user: ReturnType<typeof userEvent.setup>, name: string) => {
    await user.click(await screen.findByRole("button", { name: `${name} 연결 끊기` }));
    await user.click(within(screen.getByRole("dialog")).getByRole("button", { name: "연결 끊기" }));
  };

  it("says the AI just connected", async () => {
    grants("Claude");
    await justConnected();

    expect(await screen.findByRole("heading", { name: "Claude와 연결됐어요" })).toBeVisible();
  });

  it("stops saying so once that one is cut, with another left, and on a reopen", async () => {
    grants("Claude", "ChatGPT");
    const user = userEvent.setup();
    const first = await justConnected();

    await cut(user, "Claude");

    await waitFor(() => {
      expect(linked()).not.toBeInTheDocument();
    });
    expect(screen.queryByText("Claude에서 이렇게 말해 보세요")).not.toBeInTheDocument();
    expect(screen.getByText("ChatGPT에서 이렇게 말해 보세요")).toBeVisible();

    first.unmount();
    await justConnected();
    await screen.findByRole("button", { name: "ChatGPT 연결 끊기" });
    expect(linked()).not.toBeInTheDocument();
  });

  it("keeps saying so while another is cut, or where its own cut fails", async () => {
    const state = grants("Claude", "ChatGPT");
    const user = userEvent.setup();
    await justConnected();

    await cut(user, "ChatGPT");
    await waitFor(() => {
      expect(screen.queryByRole("button", { name: "ChatGPT 연결 끊기" })).not.toBeInTheDocument();
    });
    expect(linked()).toBeVisible();

    state.cutDown = true;
    await cut(user, "Claude");
    expect(await screen.findByText("연결을 끊지 못했어요. 다시 시도해 주세요.")).toBeVisible();
    expect(linked()).toBeVisible();
  });
});

describe("connecting Claude", () => {
  const link = (name: string) => screen.getByRole("link", { name });

  it("opens Claude's window filled in, and goes to the list once the user is back connected", async () => {
    const state = grants();
    const user = userEvent.setup();
    await render(() => <ClaudeConnect />, {});
    expect(link("Claude에 연결하기")).toHaveAttribute(
      "href",
      `https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=${encodeURIComponent("알아몰라")}&connectorUrl=${encodeURIComponent(serverUrl)}`,
    );
    expect(link("Claude에 연결하기")).toHaveAttribute("target", "_blank");

    await user.click(link("Claude에 연결하기"));
    await comeBack();
    expect(screen.queryByText(notYet)).not.toBeInTheDocument();
    expect(link("Claude 다시 열기")).toBeVisible();
    // The come-back's read has answered once the check after it has.
    await user.click(screen.getByRole("button", { name: "연결 확인" }));
    expect(await screen.findByText(notYet)).toBeVisible();
    expect(testRouter.replace).not.toHaveBeenCalled();
    state.held = [{ id: "client-9", name: "Claude" }];
    await comeBack();

    await waitFor(() => {
      expect(testRouter.replace).toHaveBeenCalledWith(
        "/account/connect?connected=claude&client=client-9",
      );
    });
  });

  it("says it is not connected on a check that finds nothing, and not where the list fails", async () => {
    const state = grants();
    const user = userEvent.setup();
    await render(() => <ClaudeConnect />, {});
    await user.click(link("Claude에 연결하기"));

    await user.click(screen.getByRole("button", { name: "연결 확인" }));
    expect(await screen.findByText(notYet)).toBeVisible();
    state.down = true;
    await user.click(screen.getByRole("button", { name: "연결 확인" }));

    expect(await screen.findByText(listFailed)).toBeVisible();
    expect(screen.queryByText(notYet)).not.toBeInTheDocument();
    expect(testRouter.replace).not.toHaveBeenCalled();
  });

  it("says what to try where the added one was not connected", async () => {
    grants();
    const user = userEvent.setup();
    await render(() => <ClaudeConnect />, {});
    await user.click(link("Claude에 연결하기"));
    expect(screen.queryByText(alreadyAdded)).not.toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "연결 확인" }));

    expect(await screen.findByText(alreadyAdded)).toBeVisible();
  });

  it.each([
    ["the filled-in page", "Claude", () => <ClaudeConnect />],
    ["the by-hand page", "Claude", () => <ClaudeByHand />],
    ["ChatGPT's page", "ChatGPT", () => <ChatGptConnect />],
  ])("sends %s to the list where %s is connected already", async (_, name, page) => {
    grants(name);
    await render(page, {});

    await waitFor(() => {
      expect(testRouter.replace).toHaveBeenCalledWith("/account/connect");
    });
  });

  it("stays on the page where only another is connected", async () => {
    grants("Other App");
    const user = userEvent.setup();
    await render(() => <ClaudeConnect />, {});
    await user.click(link("Claude에 연결하기"));

    await user.click(screen.getByRole("button", { name: "연결 확인" }));

    expect(await screen.findByText(notYet)).toBeVisible();
    expect(testRouter.replace).not.toHaveBeenCalled();
  });

  it("adds by hand a step at a time, copying the whole address first", async () => {
    grants();
    const user = userEvent.setup();
    await render(() => <ClaudeByHand />, {});
    expect(screen.queryByRole("link", { name: "Claude 열기" })).not.toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "주소 복사" }));
    expect(await navigator.clipboard.readText()).toBe(serverUrl);
    const open = await screen.findByRole("link", { name: "Claude 열기" });
    expect(open).toHaveAttribute("href", "https://claude.ai/customize/connectors");
    await user.click(open);
    expect(screen.getByRole("button", { name: "연결 확인" })).toBeVisible();

    await user.click(screen.getByRole("button", { name: "주소 복사하기" }));
    expect(screen.getByRole("button", { name: "주소 복사" })).toBeVisible();
  });
});

describe("connecting ChatGPT", () => {
  it("sends a narrow page to a computer, copying the site's address", async () => {
    grants();
    const user = userEvent.setup();
    await render(() => <ChatGptConnect />, {});

    expect(screen.getByRole("heading", { name: "컴퓨터에서 연결해 주세요" })).toBeVisible();
    expect(screen.queryByRole("link", { name: "ChatGPT 열기" })).not.toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "주소 복사" }));

    expect(await navigator.clipboard.readText()).toBe("https://knowno.app");
  });

  it("walks a wide page through three steps to the list", async () => {
    wide();
    const state = grants();
    const user = userEvent.setup();
    await render(() => <ChatGptConnect />, {});

    await user.click(screen.getByRole("button", { name: "주소 복사" }));
    expect(await navigator.clipboard.readText()).toBe(serverUrl);
    const open = await screen.findByRole("link", { name: "ChatGPT 열기" });
    expect(open).toHaveAttribute("href", "https://chatgpt.com/plugins");
    await user.click(open);
    await user.click(screen.getByRole("button", { name: "연결 확인" }));
    expect(await screen.findByText(notYet)).toBeVisible();
    expect(screen.queryByText(alreadyAdded)).not.toBeInTheDocument();
    state.held = [{ id: "client-1", name: "ChatGPT" }];
    await user.click(screen.getByRole("button", { name: "연결 확인" }));

    await waitFor(() => {
      expect(testRouter.replace).toHaveBeenCalledWith(
        "/account/connect?connected=chatgpt&client=client-1",
      );
    });
  });
});
