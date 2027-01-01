import { strict as assert } from "node:assert";

import { authenticate, claimsOf } from "./auth.ts";

const ADA = "0199a000-0000-7000-8000-00000000000a";

function jwt(payload: Record<string, unknown>): string {
  const part = (value: unknown) =>
    btoa(
      String.fromCharCode(...new TextEncoder().encode(JSON.stringify(value))),
    )
      .replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
  return `${part({ alg: "ES256" })}.${part(payload)}.signature`;
}

/** Asks as [token] with an Auth that accepts every token as Ada's, and counts what it was asked. */
async function asked(token: string) {
  let requests = 0;
  const userId = await authenticate(`Bearer ${token}`, {
    url: "https://project.test",
    serviceRoleKey: "service",
    fetch: () => {
      requests++;
      return Promise.resolve(Response.json({ id: ADA, is_anonymous: false }));
    },
  });
  return { userId, requests };
}

Deno.test("a connected program's token is refused before Auth is asked, and a sign-in's is not", async () => {
  const signIn = { sub: ADA, aud: "authenticated", role: "authenticated" };
  for (const client_id of ["claude", "", null]) {
    assert.deepEqual(await asked(jwt({ ...signIn, client_id })), {
      userId: null,
      requests: 0,
    });
  }
  // Control: the same token without the claim, which the same Auth accepts.
  assert.deepEqual(await asked(jwt(signIn)), { userId: ADA, requests: 1 });
});

Deno.test("a payload is read in base64url and UTF-8, and one that is no object is none", () => {
  const claims = { name: "알아몰라 ??>>", client_id: "claude" };
  assert.deepEqual(claimsOf(jwt(claims)), claims);
  for (const token of ["", "key", "a.%%.c", "a.W10.c", "a.bnVsbA.c"]) {
    assert.equal(claimsOf(token), null);
  }
});
