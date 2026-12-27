// @vitest-environment node
import { http, HttpResponse } from "msw";
import { beforeEach, describe, expect, it, vi } from "vitest";

import { signInAgain } from "@/features/admin/actions";
import { supabaseUrl } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { currentCookies, setRequestCookies } from "@/testing/next-headers";
import { redirectTarget } from "@/testing/redirect";
import { signedInCookies } from "@/testing/session";

vi.mock("next/headers", () => import("@/testing/next-headers"));

const kept = () => currentCookies().find(({ name }) => name === "knowno-admin-return")?.value;

describe("다시 로그인", () => {
  beforeEach(async () => {
    setRequestCookies(await signedInCookies());
  });

  it("signs out to /login, keeping the page the admin stood on", async () => {
    const page = "/users?user=0f8fad5b-d9cb-469f-a165-70867728950e";
    expect(await redirectTarget(signInAgain({ error: null }, page))).toBe("/login?signedOut=1");
    expect(kept()).toBe(page);
  });

  it("signs out keeping nothing for an address outside the admin area", async () => {
    for (const from of ["https://example.com/", "//example.com", "/oauth/consent"]) {
      setRequestCookies(await signedInCookies());
      await redirectTarget(signInAgain({ error: null }, from));
      expect(kept(), from).toBeUndefined();
    }
    // Control: an admin page is kept.
    setRequestCookies(await signedInCookies());
    await redirectTarget(signInAgain({ error: null }, "/keys"));
    expect(kept()).toBe("/keys");
  });

  it("keeps nothing where signing out failed", async () => {
    server.use(
      http.post(`${supabaseUrl}/auth/v1/logout`, () => new HttpResponse(null, { status: 503 })),
    );
    expect((await signInAgain({ error: null }, "/keys")).error).toMatch(/로그아웃하지 못했어요/);
    expect(kept()).toBeUndefined();
  });
});
