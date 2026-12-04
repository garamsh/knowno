import { describe, expect, it } from "vitest";

import { EnvError, parseEnv, parseHosts } from "../env";

const valid = {
  NEXT_PUBLIC_SUPABASE_URL: "https://project.supabase.co",
  NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: "sb_publishable_abc",
};

/** An unsigned JWT-shaped key claiming [claims]; only the payload is read. */
function jwt(claims: object): string {
  const part = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");
  return `${part({ alg: "HS256" })}.${part(claims)}.signature`;
}

describe("parseEnv", () => {
  it("returns the URL and the publishable key", () => {
    expect(parseEnv(valid)).toEqual({
      supabaseUrl: "https://project.supabase.co",
      supabasePublishableKey: "sb_publishable_abc",
    });
  });

  it("rejects a missing or non-http URL", () => {
    for (const url of [undefined, "", "project.supabase.co", "ftp://project.supabase.co"]) {
      expect(() => parseEnv({ ...valid, NEXT_PUBLIC_SUPABASE_URL: url })).toThrow(EnvError);
    }
  });

  it("accepts a JWT with role anon", () => {
    const key = jwt({ iss: "supabase", role: "anon" });
    expect(parseEnv({ ...valid, NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: key })).toMatchObject({
      supabasePublishableKey: key,
    });
  });

  it("rejects a key that is not a publishable key", () => {
    for (const key of [
      undefined,
      "",
      "sb_secret_abc",
      jwt({ role: "service_role" }),
      jwt({}),
      jwt({ role: "anon" }).split(".").slice(0, 2).join("."),
      "eyJhbGciOiJIUzI1NiJ9.not-json.x",
    ]) {
      expect(() => parseEnv({ ...valid, NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: key })).toThrow(
        "NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY is not a Supabase publishable key",
      );
    }
  });
});

describe("parseHosts", () => {
  it("names the service's origin and its admin host's, the port kept", () => {
    expect(parseHosts({ KNOWNO_SERVICE_ORIGIN: "https://knowno.app" })).toEqual({
      service: { origin: "https://knowno.app", host: "knowno.app" },
      admin: { origin: "https://admin.knowno.app", host: "admin.knowno.app" },
    });
    expect(parseHosts({ KNOWNO_SERVICE_ORIGIN: "http://localhost:3000" }).admin).toEqual({
      origin: "http://admin.localhost:3000",
      host: "admin.localhost:3000",
    });
  });

  it("rejects a missing value, and one that is not an http(s) origin alone", () => {
    for (const origin of [
      undefined,
      "",
      "knowno.app",
      "ftp://knowno.app",
      "https://knowno.app/",
      "https://knowno.app/admin",
      "https://knowno.app?x=1",
    ]) {
      expect(() => parseHosts({ KNOWNO_SERVICE_ORIGIN: origin }), String(origin)).toThrow(
        "KNOWNO_SERVICE_ORIGIN is not an http(s) origin",
      );
    }
  });
});
