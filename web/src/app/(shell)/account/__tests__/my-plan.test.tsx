import { cleanup, screen, within } from "@testing-library/react";
import { http, HttpResponse } from "msw";
import { describe, expect, it, vi } from "vitest";

import { supabaseUrl } from "@/testing/mocks/handlers";
import { FakePostgrest } from "@/testing/mocks/postgrest";
import { myPlan, planRow } from "@/testing/mocks/my-plan";
import { server } from "@/testing/mocks/server";
import { setRequestCookies } from "@/testing/next-headers";
import { render } from "@/testing/render";
import { signedInCookies } from "@/testing/session";

import { Profile } from "../_components/profile";
import { Connect } from "../connect/connect";
import { Plan } from "../plan/plan";

vi.mock("next/headers", () => import("@/testing/next-headers"));

const failed = "서버에 연결할 수 없어요. 연결을 확인하고 다시 시도해 주세요.";
const buy = "플러스는 알아몰라 앱의 내 플랜에서 시작할 수 있어요.";
const managed = "구독은 구매한 스토어에서 관리해요.";

async function page(
  component: () => Promise<React.ReactNode>,
  kind: Parameters<typeof planRow>[0] | null,
  fields = {},
) {
  server.use(...new FakePostgrest().handlers);
  if (kind !== null) server.use(myPlan(planRow(kind, fields)));
  setRequestCookies([...(await signedInCookies()), { name: "smartman-tz", value: "Asia/Seoul" }]);
  return render(component, {});
}

const plan = () => within(screen.getByRole("region", { name: "내 플랜" }));
const row = (title: string) => plan().getByText(title).closest("p");

describe("내 플랜's row on 설정", () => {
  it("names the plan and opens its page", async () => {
    for (const [kind, name] of [
      ["free", "무료"],
      ["plus-store", "플러스"],
      ["pro-store", "프로"],
    ] as const) {
      document.body.innerHTML = "";
      await page(Profile, kind);
      const link = screen.getByRole("link", { name: new RegExp(`^내 플랜\\s*${name}$`) });
      expect(link).toHaveAttribute("href", "/account/plan");
    }
  });

  it("says the plan could not be read, and locks nothing", async () => {
    await page(Profile, null);
    expect(screen.getByRole("link", { name: /^내 플랜\s*불러오지 못함$/ })).toBeVisible();
    expect(screen.getByRole("link", { name: "AI 연결" })).toHaveAttribute(
      "href",
      "/account/connect",
    );
  });

  it("marks AI 연결 as 플러스's on 무료, and still opens it, where a connection is cut", async () => {
    await page(Profile, "free");
    expect(screen.getByRole("link", { name: /^AI 연결\s*플러스 전용$/ })).toHaveAttribute(
      "href",
      "/account/connect",
    );
  });
});

describe("the 내 플랜 page", () => {
  it("shows 무료, the photos used, and where 플러스 is bought, with no link or button to buy", async () => {
    await page(Plan, "free");
    expect(row("플랜")).toHaveTextContent("플랜무료");
    expect(row("사진")).toHaveTextContent("사진3/10장");
    expect(plan().getByText(buy)).toBeVisible();
    expect(plan().queryByText(managed)).not.toBeInTheDocument();
    expect(plan().queryByRole("link")).not.toBeInTheDocument();
    expect(plan().queryByRole("button")).not.toBeInTheDocument();
  });

  it("says the photos are used up where more were read than the plan allows, as after 플러스 ended", async () => {
    await page(Plan, "free", { used: 30, photo_limit: 1 });
    expect(row("사진")).toHaveTextContent("사진1장을 다 썼어요");
    expect(plan().queryByText(/30/)).not.toBeInTheDocument();
    document.body.innerHTML = "";
    await page(Plan, "free", { used: 1, photo_limit: 1 });
    expect(row("사진"), "control: at the limit").toHaveTextContent("사진1/1장");
  });

  it("shows a store plan's name, renewal date and where it is managed, and its end when it does not renew", async () => {
    await page(Plan, "plus-store");
    expect(row("플랜")).toHaveTextContent("플러스");
    expect(row("사진")).toHaveTextContent("7/100장");
    expect(row("다음 갱신")).toHaveTextContent("2026년 12월 1일");
    expect(plan().getByText(managed)).toBeVisible();
    expect(plan().queryByText(buy), "control: a paid user is not offered 플러스").toBeNull();
    document.body.innerHTML = "";
    await page(Plan, "pro-store");
    expect(row("플랜")).toHaveTextContent("프로");
    expect(row("이용 기간")).toHaveTextContent("2026년 12월 1일까지");
  });

  it("tells an admin and a 무제한 user nothing to buy, and shows no limit", async () => {
    for (const kind of ["admin", "unlimited"] as const) {
      document.body.innerHTML = "";
      await page(Plan, kind);
      expect(plan().getByText("제한 없이 쓸 수 있어요")).toBeVisible();
      expect(plan().queryByText(/플러스/)).not.toBeInTheDocument();
      expect(plan().queryByText(/App Store/)).not.toBeInTheDocument();
      expect(plan().queryByText(/알아몰라 앱/)).not.toBeInTheDocument();
    }
  });

  it("offers to read again while the plan is unknown", async () => {
    await page(Plan, null);
    expect(screen.getByRole("alert")).toHaveTextContent(failed);
    expect(screen.getByRole("button", { name: "다시 시도" })).toBeVisible();
  });
});

describe("the AI 연결 page", () => {
  const open = (kind: Parameters<typeof planRow>[0] | null) => {
    server.use(http.get(`${supabaseUrl}/auth/v1/user/oauth/grants`, () => HttpResponse.json([])));
    return page(async () => {
      for (const { name, value } of await signedInCookies()) document.cookie = `${name}=${value}`;
      return Connect({ searchParams: Promise.resolve({}) });
    }, kind);
  };
  const claude = () => screen.findByText("Claude 무료 요금제로도 연결할 수 있어요");

  it("keeps an AI's page from 무료, and says why", async () => {
    await open("free");

    expect((await claude()).closest("a")).toBeNull();
    expect((await claude()).closest("button")).not.toBeNull();
  });

  it("opens it to a paid user, a 무제한 user, an admin, and while the plan is unknown", async () => {
    for (const kind of ["plus-store", "unlimited", "admin", null] as const) {
      cleanup();
      await open(kind);

      expect((await claude()).closest("a")).toHaveAttribute("href", "/account/connect/claude");
    }
  });
});
