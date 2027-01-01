import { screen, within } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { FakePostgrest } from "@/testing/mocks/postgrest";
import { supabaseUnreachable, testUser } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { redirectTarget } from "@/testing/redirect";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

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
