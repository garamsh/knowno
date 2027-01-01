import { screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { FakePostgrest } from "@/testing/mocks/postgrest";
import { supabaseUnreachable, testUser } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { redirectTarget } from "@/testing/redirect";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { AiConnection } from "../_components/ai-connection";
import { Profile } from "../_components/profile";
import AboutPage from "../about/page";
import DisplayPage from "../display/page";
import { Me } from "../me/me";
import AccountPage from "../page";

vi.mock("next/headers", () => import("@/testing/next-headers"));

/** Where each row on the page leads, in order. */
const rows = () =>
  screen.getAllByRole("link").map((link) => [link.textContent, link.getAttribute("href")]);

describe("설정", () => {
  beforeEach(async () => {
    setRequestCookies(await signedInCookies());
    server.use(...new FakePostgrest().handlers);
  });

  it("shows the account, then each row with the page it opens, and no 학습 with no conversation kept", async () => {
    await render(Profile, {});

    expect(rows()).toEqual([
      [`${testUser.email.charAt(0).toUpperCase()}${testUser.email}`, "/account/me"],
      ["내 플랜불러오지 못함", "/account/plan"],
      ["AI 연결", "/account/connect"],
      ["화면", "/account/display"],
      ["앱 정보", "/account/about"],
    ]);
  });

  it("shows the email and sign-out on 계정", async () => {
    await render(Me, {});

    expect(screen.getByText("이메일").closest("p")).toHaveTextContent(testUser.email);
    expect(screen.getByRole("button", { name: "로그아웃" })).toBeEnabled();
  });

  it("says the server cannot be reached, and keeps the rows that need none", async () => {
    server.use(supabaseUnreachable);

    await render(Profile, {});

    expect(screen.getByRole("alert")).toHaveTextContent(
      "서버에 연결할 수 없어요. 연결을 확인하고 다시 시도해 주세요.",
    );
    expect(
      within(screen.getByRole("alert")).getByRole("button", { name: "다시 시도" }),
    ).toBeInTheDocument();
    expect(rows()).toEqual([
      ["AI 연결", "/account/connect"],
      ["화면", "/account/display"],
      ["앱 정보", "/account/about"],
    ]);
  });

  it("states the MCP server's address and how to add it in Claude and in ChatGPT under AI 연결", async () => {
    await render(() => <AiConnection />, {});

    const section = within(screen.getByRole("region", { name: "AI 연결" }));
    expect(section.getByText("서버 주소").nextElementSibling).toHaveTextContent(
      /^https:\/\/api\.knowno\.app\/functions\/v1\/mcp$/,
    );
    const claude = section.getByText("Claude에 연결하는 방법").closest("details");
    expect(claude).toHaveTextContent(
      "확인 창에서 계속, 확인 후 추가를 차례로 눌러요. 그다음 연결을 누르고 알아몰라로 로그인해요.",
    );
    expect(claude).toHaveTextContent(
      "직접 추가하려면 claude.ai/customize/connectors를 열고 오른쪽 위 추가에서 커스텀 커넥터 추가를 골라요. 서버 URL 칸에 서버 주소를 붙여 넣고 계속을 눌러요. 직접 추가하는 커넥터에는 확인 안내가 나와요. 확인 후 추가를 눌러요. 추가한 뒤 연결을 누르고 알아몰라로 로그인해요.",
    );
    const connect = claude?.querySelector("a");
    expect(connect).toHaveTextContent("Claude에 연결하기");
    expect(connect).toHaveAttribute(
      "href",
      "https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=%EC%95%8C%EC%95%84%EB%AA%B0%EB%9D%BC&connectorUrl=https%3A%2F%2Fapi.knowno.app%2Ffunctions%2Fv1%2Fmcp",
    );
    expect(connect).toHaveAttribute("target", "_blank");
    expect(section.getByText("ChatGPT에 연결하는 방법").nextElementSibling).toHaveTextContent(
      "컴퓨터에서만 연결할 수 있어요. chatgpt.com/plugins의 더하기에서 Add custom MCP server를 골라요. 이름을 적고 Server URL 칸에 서버 주소를 붙여 넣은 뒤, 확인란에 체크하고 Create as a plugin을 눌러요. Continue to 알아몰라를 누르고 로그인해요. 알아몰라에서 연결을 눌러요.",
    );
    expect(
      section.getByText(/노트와 카드를 읽고, 추가하고, 고치고, 지울 수 있어요\./),
    ).toBeVisible();
  });

  it("copies the whole server address at a press of its row and says so", async () => {
    const user = userEvent.setup();
    await render(() => <AiConnection />, {});

    await user.click(screen.getByRole("button", { name: /서버 주소/ }));

    expect(await navigator.clipboard.readText()).toBe("https://api.knowno.app/functions/v1/mcp");
    expect(screen.getByRole("status")).toHaveTextContent("서버 주소를 복사했어요");
  });

  it("says the address was not copied where the browser refuses", async () => {
    const user = userEvent.setup();
    vi.spyOn(navigator.clipboard, "writeText").mockRejectedValue(new DOMException("denied"));
    await render(() => <AiConnection />, {});

    await user.click(screen.getByRole("button", { name: /서버 주소/ }));

    expect(screen.getByRole("status")).toHaveTextContent(
      "서버 주소를 복사하지 못했어요. 다시 시도해 주세요.",
    );
  });

  it("offers the three themes under 테마 on 화면", async () => {
    await render(DisplayPage, {});

    const themes = within(screen.getByRole("radiogroup", { name: "테마" }));
    expect(themes.getAllByRole("radio")).toHaveLength(3);
    expect(screen.getByRole("link", { name: "뒤로" })).toHaveAttribute("href", "/account");
  });

  it("links to the terms and the privacy policy on 앱 정보", async () => {
    await render(AboutPage, {});

    expect(screen.getByRole("link", { name: "이용약관" })).toHaveAttribute("href", "/terms");
    expect(screen.getByRole("link", { name: "개인정보 처리방침" })).toHaveAttribute(
      "href",
      "/privacy",
    );
  });

  it("redirects to /login without a session", async () => {
    setRequestCookies([]);

    expect(await redirectTarget(render(Profile, {}))).toBe("/login");
  });

  it("is titled 설정", async () => {
    await render(AccountPage, {});

    expect(screen.getByRole("heading", { level: 1, name: "설정" })).toBeInTheDocument();
  });
});
