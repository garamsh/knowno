"use client";

import { useCallback, useEffect, useState } from "react";

import { createClient } from "@/supabase/browser";

/** An app the user allowed to use the account, by the name it registered. */
export type Connection = { clientId: string; name: string; grantedAt: string };

export const isClaude = ({ name }: Connection) => name.toLowerCase().includes("claude");
export const isChatGpt = ({ name }: Connection) => name.toLowerCase().includes("chatgpt");

/** The account's OAuth grants as the sign-in server lists them, or null where it does not. */
export async function readConnections(): Promise<Connection[] | null> {
  try {
    const { data, error } = await createClient().auth.oauth.listGrants();
    if (error) return null;
    return data.map(({ client, granted_at }) => ({
      clientId: client.id,
      name: client.name || client.id,
      grantedAt: granted_at,
    }));
  } catch {
    return null;
  }
}

/** Whether the sign-in server cut [clientId]'s grant. */
export async function revokeConnection(clientId: string): Promise<boolean> {
  try {
    const { error } = await createClient().auth.oauth.revokeGrant({ clientId });
    return error === null;
  } catch {
    return false;
  }
}

/** The connections, read as the page opens: undefined while they are read, null where they cannot be. */
export function useConnections() {
  const [connections, setConnections] = useState<Connection[] | null>();
  const reload = useCallback(async () => {
    const read = await readConnections();
    setConnections(read);
    return read;
  }, []);
  useEffect(() => {
    void readConnections().then(setConnections);
  }, []);
  return { connections, reload };
}
