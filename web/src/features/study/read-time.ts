import "server-only";

import { connection } from "next/server";

/**
 * The server's time at this request, read at request time as Next documents under
 * `cacheComponents`: after `connection()`, inside a Suspense boundary. A cookie's read is not
 * enough before the clock's: beside each navigation by a link Next prerenders the page once more
 * with the request's cookies, and refuses the clock there.
 */
export async function readRequestTime(): Promise<number> {
  await connection();
  return Date.now();
}
