import { NextResponse, type NextRequest } from "next/server";

import { type Hosts, hosts } from "@/env";
import { adminReturnCookie, adminReturnPath } from "@/supabase/admin-return";
import { consentCookie } from "@/supabase/consent-cookie";
import { readSession } from "@/supabase/session";
import { createSessionClient } from "@/supabase/session-client";

/** The paths a signed-out visitor may open on the service's host; `/api` is outside the matcher. */
const publicPaths = new Set([
  "/login",
  "/auth/callback",
  "/terms",
  "/privacy",
  "/terms/2027-01-04",
  "/privacy/2027-01-04",
  "/terms/2026-11-30",
  "/privacy/2026-12-22",
]);

/** Where the page a visitor with no session sees at `/` lives, which `/` is rewritten into (ADR 0383). */
const introPath = "/intro";

/** The paths a signed-out visitor may open on the admin host: its sign-in and the code exchange. */
const adminPublicPaths = new Set(["/login", "/auth/callback"]);

/** Where the admin area's routes live under `src/app/`, which the admin host's paths are rewritten into. */
const adminRoot = "/admin";

/**
 * The request header every admin page is given: the origin of the service whose admin host it is,
 * which the admin menu's "서비스 열기" opens.
 */
export const serviceOriginHeader = "x-knowno-service-origin";

/**
 * Serves the admin area on its own host and the service on every other (ADR 0178). The service's
 * `/admin` and every path below it move permanently to the same path on the admin host, and every
 * path of the admin host but the code exchange is rewritten into the admin area, so no page of the
 * service opens there. On both hosts it refreshes the Supabase session, whose cookies stay on the
 * host that set them, and sends a signed-out visitor to that host's `/login`; on the service's it
 * keeps an AI app's consent to return to after sign-in (ADR 0126), and serves a visitor with no
 * session cookie the intro page at `/` (ADR 0383); on the admin host it opens, once, the page an
 * admin left to sign in again. Server Actions re-verify the
 * session themselves (stack-nextjs §5).
 */
export async function proxy(request: NextRequest) {
  const { pathname, searchParams, search } = request.nextUrl;
  const deployment = hosts();
  const host = requestedHost(request, deployment);
  if (host === "misdirected") return new NextResponse(null, { status: 421 });
  // Only the proxy names the service's origin to a page: a value the client sent never reaches one.
  request.headers.delete(serviceOriginHeader);
  const onAdminHost = host === "admin";
  if (!onAdminHost && (pathname === adminRoot || pathname.startsWith(`${adminRoot}/`))) {
    const path = pathname.slice(adminRoot.length) || "/";
    return NextResponse.redirect(`${deployment.admin.origin}${path}${search}`, 308);
  }

  // The intro page has one address, `/`.
  if (!onAdminHost && pathname === introPath) {
    const home = request.nextUrl.clone();
    home.pathname = "/";
    return NextResponse.redirect(home, 308);
  }
  // Read before the session is, which clears the cookies of one that has ended.
  const introduced = !onAdminHost && pathname === "/" && asksForIntro(request);

  let response = NextResponse.next({ request });
  // What Supabase asks of the response besides the cookies: that no cache keeps it.
  let sessionHeaders: Record<string, string> = {};
  const supabase = createSessionClient({
    getAll: () => request.cookies.getAll(),
    setAll: (cookiesToSet, headers) => {
      for (const { name, value } of cookiesToSet) request.cookies.set(name, value);
      response = NextResponse.next({ request });
      for (const { name, value, options } of cookiesToSet) {
        response.cookies.set(name, value, options);
      }
      sessionHeaders = headers;
      for (const [name, value] of Object.entries(headers)) response.headers.set(name, value);
    },
  });

  const session = await readSession(supabase);
  if (onAdminHost) {
    if (session.kind === "signed-out" && !adminPublicPaths.has(pathname)) {
      return toLogin(request, response);
    }
    if (pathname === "/auth/callback") return response;
    // Sign-in always opens `/`: the page the admin left to sign in again opens instead, once.
    const left = request.cookies.get(adminReturnCookie)?.value;
    const path = adminReturnPath(left);
    if (session.kind === "signed-in" && pathname === "/" && path !== null) {
      return openOnce(request, response, path, adminReturnCookie);
    }
    return intoAdminArea(request, response, sessionHeaders, deployment.service.origin);
  }

  if (session.kind === "signed-out" && introduced) return intro(request);
  if (session.kind === "signed-out" && !publicPaths.has(pathname)) {
    const redirect = toLogin(request, response);
    const authorization = searchParams.get("authorization_id");
    if (pathname === "/oauth/consent" && authorization && AUTHORIZATION_ID.test(authorization)) {
      redirect.cookies.set(consentCookie, authorization, {
        httpOnly: true,
        sameSite: "lax",
        secure: request.nextUrl.protocol === "https:",
        path: "/",
        maxAge: consentCookieSeconds,
      });
    }
    return redirect;
  }
  // Sign-in always opens `/`: an AI app's consent the visitor left to sign in opens instead, once.
  const pending = request.cookies.get(consentCookie)?.value;
  if (session.kind === "signed-in" && pathname === "/" && pending !== undefined) {
    if (!AUTHORIZATION_ID.test(pending)) {
      response.cookies.delete(consentCookie);
      return response;
    }
    return openOnce(request, response, `/oauth/consent?authorization_id=${pending}`, consentCookie);
  }
  return response;
}

/**
 * Which of the [deployment]'s hosts a request is for, by its headers alone: behind `next start`
 * and the standalone server the request's URL names the server's own address (Next.js 16.4.1,
 * `server/lib/router-utils/resolve-routes.js`).
 *
 * - The Host header, where it names one of the two.
 * - Otherwise `X-Forwarded-Host`, where it names one. A Server Action's redirect is rendered by a
 *   fetch to the server's own address, which carries the action's `X-Forwarded-Host` and not its
 *   Host (`server/app-render/action-handler.js`, `server/base-server.js`).
 * - `misdirected` where the two name different hosts of the deployment. A client sends that to
 *   reach the admin area on the service's host. So does that fetch under `next dev`, whose own
 *   address is the service's, and refused, it leaves the redirect to the browser.
 * - `unknown` where neither names one: an IP address, or any other address, served as the
 *   service.
 */
function requestedHost(
  request: NextRequest,
  deployment: Hosts,
): "service" | "admin" | "misdirected" | "unknown" {
  const named = (value: string | undefined) => {
    const host = value?.trim().toLowerCase();
    if (host === deployment.admin.host) return "admin";
    if (host === deployment.service.host) return "service";
    return null;
  };
  const byHost = named(request.headers.get("host") ?? undefined);
  const byForwarded = named(request.headers.get("x-forwarded-host")?.split(",")[0]);
  if (byHost === null) return byForwarded ?? "unknown";
  return byForwarded === null || byForwarded === byHost ? byHost : "misdirected";
}

/**
 * The admin host's [request] rewritten into the admin area: `/users` serves `/admin/users`, with
 * the session [response] refreshed and its [headers], and the [service]'s origin for the menu.
 */
function intoAdminArea(
  request: NextRequest,
  response: NextResponse,
  headers: Record<string, string>,
  service: string,
) {
  const forwarded = new Headers(request.headers);
  forwarded.set(serviceOriginHeader, service);

  const destination = request.nextUrl.clone();
  destination.pathname = `${adminRoot}${destination.pathname === "/" ? "" : destination.pathname}`;
  const rewrite = NextResponse.rewrite(destination, { request: { headers: forwarded } });
  for (const cookie of response.cookies.getAll()) rewrite.cookies.set(cookie);
  for (const [name, value] of Object.entries(headers)) rewrite.headers.set(name, value);
  return rewrite;
}

/**
 * Whether [request], for `/`, opens the intro page for a visitor with no session: a page load
 * without a session cookie. One whose session has ended still holds the cookie and goes to
 * `/login`. So does a move or a prefetch of the client router, which `Sec-Fetch-Dest` names
 * `empty`: the router would keep the intro page as `/` and show it again after sign-in. A crawler
 * sends no such header and gets the page.
 */
function asksForIntro(request: NextRequest): boolean {
  const loadsPage = (request.headers.get("sec-fetch-dest") ?? "document") !== "empty";
  const reads = request.method === "GET" || request.method === "HEAD";
  return reads && loadsPage && !request.cookies.getAll().some(({ name }) => SESSION.test(name));
}

/**
 * The intro page at `/`. It is prerendered, which Next.js sends as storable by a shared cache for a
 * year, while `/` is 홈 to whoever is signed in: no cache may keep it.
 */
function intro(request: NextRequest) {
  const page = request.nextUrl.clone();
  page.pathname = introPath;
  const rewrite = NextResponse.rewrite(page, { request });
  rewrite.headers.set("Cache-Control", "private, no-cache, no-store, max-age=0, must-revalidate");
  return rewrite;
}

/**
 * A redirect to [path] of this host, carrying the session cookies [response] cleared or
 * refreshed, and dropping [cookie], which asked for it.
 */
function openOnce(request: NextRequest, response: NextResponse, path: string, cookie: string) {
  const [pathname, query] = path.split("?");
  const destination = request.nextUrl.clone();
  destination.pathname = pathname ?? "/";
  destination.search = query === undefined ? "" : `?${query}`;
  const redirect = NextResponse.redirect(destination);
  for (const kept of response.cookies.getAll()) redirect.cookies.set(kept);
  redirect.cookies.delete(cookie);
  return redirect;
}

/** A redirect to this host's `/login`, carrying the session cookies [response] cleared or refreshed. */
function toLogin(request: NextRequest, response: NextResponse) {
  const login = request.nextUrl.clone();
  login.pathname = "/login";
  login.search = "";
  const redirect = NextResponse.redirect(login);
  for (const cookie of response.cookies.getAll()) redirect.cookies.set(cookie);
  return redirect;
}

/**
 * The name of a cookie `@supabase/ssr` keeps a session in, whole or in numbered chunks. The code
 * verifier a sign-in leaves while it is under way, `…-auth-token-code-verifier`, is not one.
 */
const SESSION = /^sb-.+-auth-token(\.\d+)?$/;

/** How long the consent cookie is kept, as long as Supabase Auth keeps an authorization open: ten minutes. */
const consentCookieSeconds = 600;
/** The form of Supabase Auth's authorization ids, the only value the cookie may carry. */
const AUTHORIZATION_ID = /^[A-Za-z0-9_-]{1,128}$/;

export const config = {
  // The files under public/, the icons and the manifest at its root, brand/, google/ and pdfjs/, are served
  // to everyone. Only a root file is left out by its extension, so every deeper path, `/admin/x.png`
  // and the admin host's `/decks/a.svg` among them, still meets the proxy. A crawler's robots.txt and
  // sitemap.xml are left out at the root too, or it would be sent to /login.
  matcher: [
    "/((?!api|_next/static|_next/image|favicon.ico|brand/|google/|pdfjs/|robots\\.txt$|sitemap\\.xml$|[^/]+\\.(?:svg|png|webmanifest)$).*)",
  ],
};
