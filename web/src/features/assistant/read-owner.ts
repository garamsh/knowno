import "server-only";

import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

/** The account signed in, whose conversation the browser keeps; null where it cannot be known. */
export async function readOwner(): Promise<string | null> {
  const read = await readUserId(await createClient());
  return "userId" in read ? read.userId : null;
}
