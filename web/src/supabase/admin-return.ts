/**
 * The cookie holding the admin page an admin left to sign in again, which the proxy opens once
 * they are back. It holds only what [adminReturnPath] accepts.
 */
export const adminReturnCookie = "knowno-admin-return";

/** How long the cookie is kept: ten minutes, ample for a sign-in. */
export const adminReturnSeconds = 600;

const userId = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";

// The admin pages that ask for a new sign-in, and a query of the characters their addresses use,
// which hold no `@`, `%`, `/` or `\`: no email, host or other path fits.
const returnPaths = new RegExp(
  `^/(?:users(?:/${userId})?|keys|reports|plans|assistant)(?:\\?[A-Za-z0-9_=&-]*)?$`,
);

/** [value] where it is a path of one of those pages on the admin host, and otherwise null. */
export function adminReturnPath(value: unknown): string | null {
  return typeof value === "string" && value.length <= 300 && returnPaths.test(value) ? value : null;
}
