"use server";

import { createClient } from "@/supabase/server";
import { readUserId } from "@/supabase/session";

/** Whose session this browser holds now: `rejected` for none, `unreachable` where it cannot be told. */
export async function readSignedInUser() {
  return readUserId(await createClient());
}
