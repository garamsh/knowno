// @vitest-environment node
import { describe, expect, it, vi } from "vitest";

import { connectedAccessToken, testAccessToken, testUser } from "@/testing/mocks/handlers";
import { currentCookies, setRequestCookies } from "@/testing/next-headers";
import { connectedProgramCookies, signedInCookies } from "@/testing/session";

import { readUserToken } from "../function";
import { createClient } from "../server";
import { readSession, readUserId } from "../session";

vi.mock("next/headers", () => import("@/testing/next-headers"));
vi.mock("next/server", async (load) => ({
  ...(await load<typeof import("next/server")>()),
  connection: () => Promise.resolve(),
}));

type Cookie = { name: string; value: string };

/** [cookies] holding the session as plain JSON, the other form @supabase/ssr reads. */
function asJson(cookies: Cookie[]): Cookie[] {
  const value = cookies.map((cookie) => cookie.value).join("");
  const name = cookies[0]?.name.replace(/\.\d+$/u, "") ?? "";
  return [{ name, value: Buffer.from(value.replace(/^base64-/u, ""), "base64url").toString() }];
}

/** [cookies] in numbered chunks of 100 characters. */
function inChunks(cookies: Cookie[]): Cookie[] {
  const [{ name } = { name: "" }] = cookies;
  const value = cookies.map((cookie) => cookie.value).join("");
  return (value.match(/.{1,100}/gu) ?? []).map((part, i) => ({
    name: `${name}.${String(i)}`,
    value: part,
  }));
}

const forms = [
  ["as written", (cookies: Cookie[]) => cookies],
  ["as JSON", asJson],
  ["in chunks", inChunks],
] as const;

describe("the server's session", () => {
  it.each(forms)(
    "is the user's own sign-in, never a connected program's token, %s",
    async (_, form) => {
      setRequestCookies(form(await connectedProgramCookies()));
      const refused = await createClient();
      expect((await refused.auth.getSession()).data.session).toBeNull();
      expect(await readSession(refused)).toEqual({ kind: "signed-out" });
      expect(await readUserId(refused)).toEqual({ failure: "rejected" });
      const answer = await readUserToken();
      expect("refused" in answer && answer.refused.status).toBe(401);

      // Control: the same cookies around the user's own token.
      setRequestCookies(form(await signedInCookies()));
      const own = await createClient();
      expect(await readUserId(own)).toEqual({ userId: testUser.id });
      expect(await readUserToken()).toEqual({ token: testAccessToken });
    },
  );

  it("is written over a connected program's, every chunk of it", async () => {
    setRequestCookies(inChunks(await connectedProgramCookies()));
    const { error } = await (
      await createClient()
    ).auth.setSession({
      access_token: testAccessToken,
      refresh_token: "refresh-token",
    });
    expect(error).toBeNull();
    expect(await readUserToken()).toEqual({ token: testAccessToken });
    expect(JSON.stringify(currentCookies())).not.toContain(connectedAccessToken);
    expect(currentCookies()).toHaveLength(1);
  });
});
