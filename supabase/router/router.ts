/**
 * The main service of the self-hosted edge runtime: it names the function a request is for, asks a
 * signed token of the functions `config.toml` gives `verify_jwt = true`, as Supabase's hosted
 * gateway does, and hands the request to that function. It refuses a request whose body would put
 * more in hand than the functions' workers hold.
 */

/** Each function served and its `verify_jwt` in `supabase/config.toml`, which a test compares. */
export const VERIFY_JWT: ReadonlyMap<string, boolean> = new Map([
  ["assistant", true],
  ["delete-account", true],
  ["extract-cards", true],
  ["mcp", false],
  ["publish-note", true],
  ["review-sign-in", false],
  ["store-webhook", false],
  ["triage-reports", false],
]);

/**
 * The largest body a request may bring, past what `extract-cards` takes: its largest image, 6 MiB,
 * in base64 with its cursor.
 */
export const MAX_BODY_BYTES = 10 * 1024 * 1024;
/** What a request refused for the bodies already in hand is told to wait. */
const RETRY_AFTER_SECONDS = 10;

/** How long fetched signing keys are used, and how soon an unknown key id may fetch them again. */
const KEYS_KEPT_MS = 600_000;
const KEYS_REFETCH_MS = 60_000;

export type RouterDeps = {
  /** The secret HS256 tokens are signed with. */
  readonly jwtSecret: string;
  /** Where Auth publishes the public keys of its ES256 and RS256 tokens. */
  readonly jwksUrl: string;
  readonly fetch: typeof fetch;
  /** Milliseconds since the epoch, which a token's `exp` and `nbf` are compared with. */
  readonly now: () => number;
  /** The bytes of request bodies the functions hold at once, past which a request is refused. */
  readonly bodyBytesAtOnce: number;
  /**
   * How long a body may send nothing, and how long it may take in all, before its request is
   * answered 408 and its room given back.
   */
  readonly bodyIdleMs: number;
  readonly bodyMs: number;
  /** [request] with [body] in place of its own, still one `serve` can take. */
  readonly withBody: (request: Request, body: ReadableStream) => Request;
  /** The answer of function [name] to [request]. */
  readonly serve: (name: string, request: Request) => Promise<Response>;
};

type Bytes = Uint8Array<ArrayBuffer>;

export function createRouter(
  deps: RouterDeps,
): (request: Request) => Promise<Response> {
  const verifies = verifier(deps);
  let held = 0;
  return async (request) => {
    const name = new URL(request.url).pathname.split("/")[1] ?? "";
    const verifyJwt = VERIFY_JWT.get(name);
    if (verifyJwt === undefined) {
      return Response.json({ message: "Function not found" }, { status: 404 });
    }
    // A browser's preflight carries no token.
    if (verifyJwt && request.method !== "OPTIONS") {
      const token = request.headers.get("Authorization")
        ?.match(/^Bearer (.+)$/i)?.[1];
      if (token === undefined || !await verifies(token)) {
        return Response.json({ message: "Invalid JWT" }, { status: 401 });
      }
    }
    // A body's room is taken before any of it is read, so a refused request has reached no function
    // and counted nothing.
    const declared = declaredBytes(request);
    const bytes = declared ?? MAX_BODY_BYTES;
    if (bytes > MAX_BODY_BYTES) {
      return Response.json({ error: "too_large" }, { status: 413 });
    }
    // A request with no body, as a probe's GET, takes no room and is never refused.
    if (bytes > 0 && held + bytes > deps.bodyBytesAtOnce) {
      return Response.json({ error: "busy" }, {
        status: 503,
        headers: { "Retry-After": String(RETRY_AFTER_SECONDS) },
      });
    }
    held += bytes;
    try {
      if (bytes === 0) return await deps.serve(name, request);
      const body = watched(
        request.body!,
        MAX_BODY_BYTES,
        deps.bodyIdleMs,
        deps.bodyMs,
      );
      try {
        return await Promise.race([
          deps.serve(name, deps.withBody(request, body.stream)),
          body.late,
        ]);
      } finally {
        body.stop();
      }
    } finally {
      held -= bytes;
    }
  };
}

/** The bytes the request says its body has, or undefined when it does not say. */
function declaredBytes(request: Request): number | undefined {
  if (request.body === null) return 0;
  // A chunked body's length is its chunks', whatever Content-Length says beside them.
  if (request.headers.has("Transfer-Encoding")) return undefined;
  const length = request.headers.get("Content-Length");
  return length !== null && /^\d+$/.test(length) ? Number(length) : undefined;
}

/**
 * The body, failing past [cap] bytes, or once nothing has arrived for [idleMs] or it has not all
 * arrived in [totalMs], when [late] answers; [stop] ends both waits.
 */
function watched(
  body: ReadableStream<Bytes>,
  cap: number,
  idleMs: number,
  totalMs: number,
): { stream: ReadableStream; late: Promise<Response>; stop: () => void } {
  let read = 0;
  let idle: ReturnType<typeof setTimeout> | undefined;
  let total: ReturnType<typeof setTimeout> | undefined;
  let stopped = false;
  const stop = () => {
    stopped = true;
    clearTimeout(idle);
    clearTimeout(total);
  };
  const late = Promise.withResolvers<Response>();
  let control: TransformStreamDefaultController<Bytes>;
  const giveUp = () => {
    stop();
    control.error(new Error("the request body did not arrive in time"));
    late.resolve(Response.json({ error: "timeout" }, { status: 408 }));
  };
  const wait = () => {
    clearTimeout(idle);
    if (!stopped) idle = setTimeout(giveUp, idleMs);
  };
  const stream = body.pipeThrough(
    new TransformStream<Bytes, Bytes>({
      start(controller) {
        control = controller;
        total = setTimeout(giveUp, totalMs);
        wait();
      },
      transform(chunk, controller) {
        read += chunk.byteLength;
        if (read > cap) {
          controller.error(new Error(`the request body is past ${cap} bytes`));
        } else {
          controller.enqueue(chunk);
          wait();
        }
      },
      flush: stop,
    }),
  );
  return { stream, late: late.promise, stop };
}

/** Whether a token is signed by this project's Auth and in time. */
function verifier(deps: RouterDeps): (token: string) => Promise<boolean> {
  let kept: { keys: Record<string, unknown>[]; at: number } | null = null;
  const secret = crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(deps.jwtSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );

  async function publicKey(
    kid: unknown,
  ): Promise<Record<string, unknown> | undefined> {
    const age = kept === null ? Infinity : deps.now() - kept.at;
    const found = kept?.keys.find((key) => key.kid === kid);
    if (age < (found === undefined ? KEYS_REFETCH_MS : KEYS_KEPT_MS)) {
      return found;
    }
    const response = await deps.fetch(deps.jwksUrl);
    if (!response.ok) {
      await response.body?.cancel();
      console.error(`the signing keys answered ${response.status}`);
      return found;
    }
    const { keys } = await response.json();
    // Kept only as a list: anything else would break every later lookup until a restart.
    if (!Array.isArray(keys)) {
      throw new Error("the signing keys are not a list");
    }
    kept = { keys, at: deps.now() };
    return kept.keys.find((key) => key.kid === kid);
  }

  async function signed(
    header: Record<string, unknown>,
    signature: Bytes,
    data: Bytes,
  ): Promise<boolean> {
    if (header.alg === "HS256") {
      return await crypto.subtle.verify("HMAC", await secret, signature, data);
    }
    const algorithm = header.alg === "ES256"
      ? { name: "ECDSA", namedCurve: "P-256", hash: "SHA-256" }
      : header.alg === "RS256"
      ? { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }
      : null;
    if (algorithm === null) return false;
    const jwk = await publicKey(header.kid);
    if (jwk === undefined) return false;
    const key = await crypto.subtle.importKey("jwk", jwk, algorithm, false, [
      "verify",
    ]);
    return await crypto.subtle.verify(algorithm, key, signature, data);
  }

  return async (token) => {
    const parts = token.split(".");
    if (parts.length !== 3) return false;
    try {
      const header = JSON.parse(new TextDecoder().decode(decoded(parts[0])));
      const claims = JSON.parse(new TextDecoder().decode(decoded(parts[1])));
      const data = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
      if (!await signed(header, decoded(parts[2]), data)) return false;
      const seconds = deps.now() / 1000;
      return !(typeof claims.exp === "number" && claims.exp <= seconds) &&
        !(typeof claims.nbf === "number" && claims.nbf > seconds);
    } catch (error) {
      // A part that is not base64url or JSON, or a published key that cannot be read.
      console.error("a token could not be verified:", error);
      return false;
    }
  };
}

function decoded(part: string): Bytes {
  const binary = atob(part.replaceAll("-", "+").replaceAll("_", "/"));
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}
