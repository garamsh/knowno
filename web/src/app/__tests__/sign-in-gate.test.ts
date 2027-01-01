// @vitest-environment node
import { readdirSync } from "node:fs";
import path from "node:path";

import { unstable_doesMiddlewareMatch } from "next/experimental/testing/server";
import { NextRequest } from "next/server";
import { beforeAll, describe, expect, it } from "vitest";

import { config, proxy } from "@/proxy";
import { adminReturnPath } from "@/supabase/admin-return";
import { supabaseUnreachable } from "@/testing/mocks/handlers";
import { server } from "@/testing/mocks/server";
import { connectedProgramCookies, signedInCookies } from "@/testing/session";

/** `/`, which a visitor with no session opens as the intro page, and where that page lives (ADR 0383). */
const introRoutes = ["/", "/intro"];
const publicRoutes = [
  "/login",
  "/auth/callback",
  "/terms",
  "/privacy",
  "/terms/2027-01-04",
  "/privacy/2027-01-04",
  "/terms/2026-11-30",
  "/privacy/2026-12-22",
  "/api/health",
];

/** Every URL the app routes: one per page.tsx or route.ts under src/app. */
function appRoutes(): string[] {
  const appDir = path.join(import.meta.dirname, "..");
  return readdirSync(appDir, { recursive: true, encoding: "utf8" })
    .map((file) => file.split(path.sep))
    .filter((parts) => /^(page\.tsx|route\.ts)$/.test(parts.at(-1) ?? ""))
    .filter((parts) => !parts.some((part) => part.startsWith("_")))
    .map(
      (parts) =>
        "/" +
        parts
          .slice(0, -1)
          .filter((part) => !/^\(.*\)$/.test(part))
          .join("/"),
    );
}

type Cookie = { name: string; value: string };

/** The service's origin in these tests, and its admin host's. */
const service = "http://localhost:3000";
const adminHost = "http://admin.localhost:3000";

/** What a request for [pathname] meets: whether the proxy runs, and where it redirects. */
async function visit(pathname: string, cookies: Cookie[] = [], origin = service) {
  const { matched, response } = await respond(pathname, cookies, origin);
  return { matched, location: response?.headers.get("location") ?? null };
}

/**
 * The proxy's whole response to a request for [pathname] on [origin], or null where it does not
 * run, with any other [headers] the client sent. As `next start` and the standalone server hand
 * it over, the request's URL names the server's own address, and only the Host header names the
 * host the visitor asked for.
 */
async function respond(
  pathname: string,
  cookies: Cookie[] = [],
  origin = service,
  headers: Record<string, string> = {},
) {
  const url = `${origin}${pathname}`;
  const matched = unstable_doesMiddlewareMatch({
    config,
    url,
    cookies: Object.fromEntries(cookies.map(({ name, value }) => [name, value])),
  });
  if (!matched) return { matched, response: null };
  const request = new NextRequest(`${served}${pathname}`, {
    headers: {
      host: new URL(origin).host,
      cookie: cookies.map(({ name, value }) => `${name}=${value}`).join("; "),
      ...headers,
    },
  });
  return { matched, response: await proxy(request) };
}

/** The address the server listens on, which `next start` puts in every request's URL. */
const served = "http://127.0.0.1:3000";

/** The cookie the proxy keeps an AI app's consent in across sign-in. */
const consentCookie = "smartman-oauth-consent";

const routes = appRoutes();
/** The admin area's routes, which the service's host does not serve (ADR 0178). */
const isAdminRoute = (route: string) => route === "/admin" || route.startsWith("/admin/");
const adminRoutes = routes.filter(isAdminRoute);
/**
 * Routes outside the proxy's matcher that refuse a signed-out visitor themselves: 말랑이's
 * messages and photo job polls answer 401 (`features/assistant/__tests__/assistant-server.test.ts`),
 * and so do the reading of a photo and the refining of its cards
 * (`features/decks/__tests__/photo-routes.test.ts`).
 */
const selfGatedRoutes = [
  "/api/assistant",
  "/api/assistant/jobs/[id]",
  "/api/photo-cards",
  "/api/photo-cards/refine",
];
const gatedRoutes = [
  ...routes.filter(
    (route) =>
      !introRoutes.includes(route) &&
      !publicRoutes.includes(route) &&
      !selfGatedRoutes.includes(route) &&
      !isAdminRoute(route),
  ),
  "/no-such-page",
];
/** Each admin route by its path on the admin host: `/admin/users` is `/users` there. */
const adminPaths = adminRoutes.map((route) => route.slice("/admin".length) || "/");

describe("the sign-in gate", () => {
  let signedIn: Cookie[];
  beforeAll(async () => {
    signedIn = await signedInCookies();
  });

  it("finds every route the app serves", () => {
    expect(routes).toEqual(expect.arrayContaining(["/", ...publicRoutes, ...selfGatedRoutes]));
    expect(adminRoutes).toEqual(expect.arrayContaining(["/admin", "/admin/login", "/admin/users"]));
  });

  it("sends a signed-out visitor from every other route to /login", async () => {
    for (const route of gatedRoutes) {
      expect(await visit(route), route).toEqual({
        matched: true,
        location: "http://localhost:3000/login",
      });
    }
  });

  it("lets a signed-out visitor open /login, /auth/callback, the legal pages and /api/health", async () => {
    for (const route of publicRoutes) {
      expect((await visit(route)).location, route).toBeNull();
    }
  });

  it("lets a signed-in visitor open every route", async () => {
    for (const route of ["/", ...gatedRoutes]) {
      expect((await visit(route, signedIn)).location, route).toBeNull();
    }
  });

  it("sends a visitor whose session Supabase rejects to /login", async () => {
    const rejected = signedIn.map(({ name }) => ({ name, value: "base64-e30" }));
    expect((await visit("/", rejected)).location).toBe("http://localhost:3000/login");
  });

  it("sends a session made of a connected program's token to /login, on both hosts", async () => {
    const connected = await connectedProgramCookies();
    for (const route of gatedRoutes) {
      expect((await visit(route, connected)).location, route).toBe("http://localhost:3000/login");
    }
    const own = new NextRequest(served).nextUrl.origin;
    for (const path of adminPaths.filter((path) => path !== "/login")) {
      expect((await visit(path, connected, adminHost)).location, path).toBe(`${own}/login`);
      // Control: the user's own session opens the same page.
      expect((await visit(path, signedIn, adminHost)).location, path).toBeNull();
    }
  });

  it("keeps a signed-in visitor on the page while Supabase is unreachable", async () => {
    server.use(supabaseUnreachable);
    expect((await visit("/", signedIn)).location).toBeNull();
  });

  it("keeps the consent a signed-out visitor was sent from to /login, and opens it once sign-in lands on /", async () => {
    const { response: out } = await respond("/oauth/consent?authorization_id=abc_123-XYZ");
    expect(out?.headers.get("location")).toBe("http://localhost:3000/login");
    expect(out?.cookies.get(consentCookie)).toMatchObject({
      value: "abc_123-XYZ",
      httpOnly: true,
      sameSite: "lax",
      maxAge: 600,
    });

    const { response: back } = await respond("/", [
      ...signedIn,
      { name: consentCookie, value: "abc_123-XYZ" },
    ]);
    expect(back?.headers.get("location")).toBe(
      "http://localhost:3000/oauth/consent?authorization_id=abc_123-XYZ",
    );
    expect(back?.cookies.get(consentCookie)?.value).toBe("");
    // Control: without the cookie, a signed-in visitor stays on /.
    expect((await visit("/", signedIn)).location).toBeNull();
  });

  it("keeps no consent for a malformed id, and drops a malformed cookie without leaving /", async () => {
    const { response: out } = await respond("/oauth/consent?authorization_id=..%2Fadmin");
    expect(out?.headers.get("location")).toBe("http://localhost:3000/login");
    expect(out?.cookies.get(consentCookie)).toBeUndefined();

    const { response: back } = await respond("/", [
      ...signedIn,
      { name: consentCookie, value: "../admin" },
    ]);
    expect(back?.headers.get("location")).toBeNull();
    expect(back?.cookies.get(consentCookie)?.value).toBe("");
  });

  it("opens a kept consent from / alone, not from another page", async () => {
    const { response } = await respond("/decks", [
      ...signedIn,
      { name: consentCookie, value: "abc_123-XYZ" },
    ]);
    expect(response?.headers.get("location")).toBeNull();
  });
});

describe("the intro page at /", () => {
  let signedIn: Cookie[];
  beforeAll(async () => {
    signedIn = await signedInCookies();
  });

  /** Where the proxy serves `/` from, or null where it serves 홈 or redirects. */
  const servedFrom = (response: Response | null) => {
    const rewrite = response?.headers.get("x-middleware-rewrite");
    return rewrite ? new URL(rewrite).pathname : null;
  };

  it("opens for a page load without a session cookie, kept by no cache", async () => {
    for (const headers of [undefined, { "sec-fetch-dest": "document" }]) {
      const { response } = await respond("/", [], service, headers);
      expect(servedFrom(response)).toBe("/intro");
      expect(response?.headers.get("location")).toBeNull();
      expect(response?.headers.get("cache-control")).toMatch(/^private,.*no-store/);
    }
    // Control: a signed-in visitor's `/` is 홈.
    const { response } = await respond("/", signedIn);
    expect(servedFrom(response)).toBeNull();
    expect(response?.headers.get("location")).toBeNull();
  });

  it("does not open for a session that has ended, which goes to /login", async () => {
    const [name = ""] = signedIn.map((cookie) => cookie.name.replace(/\.\d+$/, ""));
    for (const ended of [name, `${name}.0`]) {
      const { response } = await respond("/", [{ name: ended, value: "base64-e30" }]);
      expect(servedFrom(response), ended).toBeNull();
      expect(response?.headers.get("location"), ended).toBe("http://localhost:3000/login");
    }
    // Control: what a sign-in left half way keeps is no session.
    const { response } = await respond("/", [{ name: `${name}-code-verifier`, value: "x" }]);
    expect(servedFrom(response)).toBe("/intro");
  });

  it("is not handed to the client router, whose moves and prefetches go to /login", async () => {
    const { response } = await respond("/", [], service, { "sec-fetch-dest": "empty" });
    expect(servedFrom(response)).toBeNull();
    expect(response?.headers.get("location")).toBe("http://localhost:3000/login");
  });

  it("has no other address: /intro moves to /, signed in or out", async () => {
    for (const cookies of [[], signedIn]) {
      const { response } = await respond("/intro", cookies);
      expect(response?.status).toBe(308);
      expect(response?.headers.get("location")).toBe("http://localhost:3000/");
    }
  });

  it("opens on www as on the service's host, and there too a signed-in visitor's / is 홈", async () => {
    const www = "http://www.localhost:3000";
    const { response } = await respond("/", [], www);
    expect(servedFrom(response)).toBe("/intro");
    expect(response?.headers.get("cache-control")).toMatch(/^private,.*no-store/);
    const { response: home } = await respond("/", signedIn, www);
    expect(servedFrom(home)).toBeNull();
    expect(home?.headers.get("location")).toBeNull();
  });

  it("does not open on the admin host", async () => {
    const { response } = await respond("/", [], adminHost);
    expect(servedFrom(response)).toBeNull();
    expect(new URL(response?.headers.get("location") ?? "", served).pathname).toBe("/login");
  });
});

describe("the admin host", () => {
  let signedIn: Cookie[];
  beforeAll(async () => {
    signedIn = await signedInCookies();
  });

  /** The cookie the admin's "다시 로그인" keeps its page in. */
  const returnCookie = "knowno-admin-return";

  it("opens the page an admin left to sign in again, once sign-in lands on /", async () => {
    // As for /login below, the server's own address, which Next.js sends as a relative path.
    const own = new NextRequest(served).nextUrl.origin;
    for (const left of [
      "/users/0f8fad5b-d9cb-469f-a165-70867728950e",
      "/users?user=0f8fad5b-d9cb-469f-a165-70867728950e&sort=studied",
      "/keys?secret=knowno_store_api_key",
      "/reports?view=settings",
    ]) {
      const cookies = [...signedIn, { name: returnCookie, value: left }];
      const { response } = await respond("/", cookies, adminHost);
      expect(response?.headers.get("location"), left).toBe(`${own}${left}`);
      expect(response?.cookies.get(returnCookie)?.value, left).toBe("");
    }
    // Signed out, it waits for the sign-in.
    const waiting = [{ name: returnCookie, value: "/keys" }];
    expect((await visit("/", waiting, adminHost)).location).toBe(`${own}/login`);
    // Control: another page than / stays where it is.
    const { response } = await respond("/plans", [...signedIn, ...waiting], adminHost);
    expect(response?.headers.get("location")).toBeNull();
    // The service's host does not read it.
    expect((await visit("/", [...signedIn, ...waiting])).location).toBeNull();
  });

  it("returns to no address but the admin pages that ask for a sign-in", async () => {
    for (const value of [
      "https://example.com/users",
      "//example.com/users",
      "/\\example.com",
      `${service}/users`,
      `${adminHost}/users`,
      "/oauth/consent?authorization_id=abc",
      "/decks",
      "/login",
      "/admin/users",
      "/users/../oauth/consent",
      "/users/not-an-id",
      "/users?user=someone@example.com",
      "/users?q=%40",
      "/keys?next=//example.com",
      "/keys#x",
      "keys",
      `/keys?key=${"a".repeat(300)}`,
    ]) {
      expect(adminReturnPath(value), value).toBeNull();
      const cookies = [...signedIn, { name: returnCookie, value }];
      const { response } = await respond("/", cookies, adminHost);
      expect(response?.headers.get("location"), value).toBeNull();
    }
    expect(adminReturnPath(undefined)).toBeNull();
    // Control: an admin page is accepted.
    expect(adminReturnPath("/keys")).toBe("/keys");
  });

  it("moves every admin route of the service's host, signed in or out, permanently to the same path there", async () => {
    for (const cookies of [[], signedIn]) {
      for (const route of [...adminRoutes, "/admin/users?q=kim&page=2"]) {
        const { response } = await respond(route, cookies);
        expect(response?.status, route).toBe(308);
        expect(response?.headers.get("location"), route).toBe(
          `${adminHost}${route.slice("/admin".length).replace(/^(\?|$)/, "/$1")}`,
        );
      }
    }
    // Control: a path that only starts with the same letters stays on the service's host.
    expect((await visit("/administer", signedIn)).location).toBeNull();
  });

  it("sends a signed-out visitor from every path but its sign-in and the code exchange to its own /login", async () => {
    // The redirect names the server's own address, the request URL's origin, which Next.js sends
    // as the relative `/login`, so the browser stays on the admin host it asked for.
    const own = new NextRequest(served).nextUrl.origin;
    for (const path of [...adminPaths.filter((path) => path !== "/login"), "/record", "/terms"]) {
      expect(await visit(path, [], adminHost), path).toEqual({
        matched: true,
        location: `${own}/login`,
      });
    }
    // Control: its sign-in and the code exchange open signed out.
    expect((await visit("/login", [], adminHost)).location).toBeNull();
    expect((await visit("/auth/callback", [], adminHost)).location).toBeNull();
  });

  it("serves every path from the admin area, so none of the service's pages opens there", async () => {
    const target = async (path: string) => {
      const { response } = await respond(path, signedIn, adminHost);
      expect(response?.headers.get("location"), path).toBeNull();
      const rewrite = response?.headers.get("x-middleware-rewrite");
      return rewrite ? new URL(rewrite).pathname : null;
    };
    for (const path of adminPaths) {
      expect(await target(path), path).toBe(path === "/" ? "/admin" : `/admin${path}`);
    }
    // Every page of the service the area has no page for is looked for in the area, and not found.
    const servicePages = routes.filter(
      (route) =>
        !isAdminRoute(route) &&
        !route.startsWith("/api/") &&
        route !== "/auth/callback" &&
        !routes.includes(route === "/" ? "/admin" : `/admin${route}`),
    );
    expect(servicePages).toEqual(
      expect.arrayContaining(["/record", "/account", "/study", "/terms", "/oauth/consent"]),
    );
    for (const route of servicePages) {
      expect(await target(route), route).toBe(`/admin${route}`);
    }
    // Control: the code exchange is the service's own route, not the area's.
    expect(await target("/auth/callback")).toBeNull();
  });

  it("takes the forwarded host where the Host header names none of the deployment's, so a Server Action's redirect, fetched on the server's own address, stays on the admin host", async () => {
    // The fetch Next.js makes to render an action's redirect: its Host is the server's address,
    // and the action's X-Forwarded-Host rides along.
    const internal = (headers: Record<string, string>) =>
      proxy(
        new NextRequest(`${served}/login`, {
          headers: { host: new URL(served).host, ...headers },
        }),
      );
    const forwarded = await internal({ "x-forwarded-host": new URL(adminHost).host });
    expect(new URL(forwarded.headers.get("x-middleware-rewrite") ?? "", served).pathname).toBe(
      "/admin/login",
    );
    // Control: without it the same fetch is the service's own `/login`.
    const plain = await internal({});
    expect(plain.headers.get("x-middleware-rewrite")).toBeNull();
  });

  it("serves no admin page on the service's host to a client that names the admin host in X-Forwarded-Host", async () => {
    const spoofed = await respond("/users", signedIn, service, {
      "x-forwarded-host": new URL(adminHost).host,
    });
    expect(spoofed.response?.status).toBe(421);
    expect(spoofed.response?.headers.get("x-middleware-rewrite")).toBeNull();
    // Control: the same request on the admin host is served from the area.
    const { response } = await respond("/users", signedIn, adminHost, {
      "x-forwarded-host": new URL(adminHost).host,
    });
    expect(new URL(response?.headers.get("x-middleware-rewrite") ?? "", served).pathname).toBe(
      "/admin/users",
    );
  });

  it("serves a host the deployment does not name as the service, and moves its /admin to the configured admin host", async () => {
    const unnamed = "http://admin.evil.example";
    const { response } = await respond("/users", signedIn, unnamed);
    expect(response?.headers.get("x-middleware-rewrite")).toBeNull();
    expect(response?.headers.get("location")).toBeNull();
    for (const origin of [unnamed, "http://evil.example", "http://127.0.0.1:3000"]) {
      const { response: moved } = await respond("/admin/users?q=kim", signedIn, origin);
      expect(moved?.status, origin).toBe(308);
      expect(moved?.headers.get("location"), origin).toBe(`${adminHost}/users?q=kim`);
    }
    // Control: the configured admin host's same path is served from the area.
    const { response: named } = await respond("/users", signedIn, adminHost);
    expect(new URL(named?.headers.get("x-middleware-rewrite") ?? "", served).pathname).toBe(
      "/admin/users",
    );
  });

  it("replaces a service origin the client sent with the configured one, and drops it on the service's host", async () => {
    const sent = { "x-knowno-service-origin": "https://evil.example", "x-other": "kept" };
    const { response: admin } = await respond("/users", signedIn, adminHost, sent);
    expect(admin?.headers.get("x-middleware-request-x-knowno-service-origin")).toBe(service);
    const { response: home } = await respond("/", signedIn, service, sent);
    expect(home?.headers.get("x-middleware-request-x-knowno-service-origin")).toBeNull();
    expect(home?.headers.get("x-middleware-override-headers")?.split(",")).not.toContain(
      "x-knowno-service-origin",
    );
    // Control: the client's other headers still reach the page, so the override is in force.
    expect(home?.headers.get("x-middleware-request-x-other")).toBe("kept");
  });

  it("runs on every admin path of the service's host and every path of the admin host, whatever its extension", async () => {
    for (const route of ["/admin/x.png", "/admin/decks/a.svg", "/admin/a.webmanifest"]) {
      const { matched, response } = await respond(route, signedIn);
      expect(matched, route).toBe(true);
      expect(response?.status, route).toBe(308);
      expect(response?.headers.get("location"), route).toBe(
        `${adminHost}${route.slice("/admin".length)}`,
      );
    }
    const { response } = await respond("/decks/a.svg", signedIn, adminHost);
    expect(new URL(response?.headers.get("x-middleware-rewrite") ?? "", served).pathname).toBe(
      "/admin/decks/a.svg",
    );
    // Control: the files of public/ are still served without it.
    for (const file of [
      "/icon-192.png",
      "/favicon.svg",
      "/brand/knowno-happy.svg",
      "/google/g-mark-dark.png",
      "/pdfjs/6.5.438/cmaps/KSCms-UHC-H.bcmap",
      "/manifest.webmanifest",
    ]) {
      expect((await respond(file)).matched, file).toBe(false);
    }
  });

  it("leaves a crawler's robots.txt and sitemap.xml to everyone, on both hosts", async () => {
    for (const origin of [service, adminHost]) {
      for (const file of ["/robots.txt", "/sitemap.xml"]) {
        expect((await respond(file, [], origin)).matched, `${origin}${file}`).toBe(false);
      }
    }
    // Control: only those two at the root are left out.
    for (const path of ["/decks/robots.txt", "/admin/sitemap.xml", "/robots.txt/x", "/other.txt"]) {
      expect((await respond(path)).matched, path).toBe(true);
    }
  });

  it("hands every admin page the service's origin, which 서비스 열기 opens", async () => {
    const { response } = await respond("/users", signedIn, adminHost);
    expect(response?.headers.get("x-middleware-request-x-knowno-service-origin")).toBe(service);
    // Control: the service's own pages are not given it.
    const { response: home } = await respond("/", signedIn);
    expect(home?.headers.get("x-middleware-request-x-knowno-service-origin")).toBeNull();
  });
});
