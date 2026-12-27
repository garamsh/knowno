/** The function's configuration, read once from the environment. */

export type Config =
  | {
    readonly kind: "configured";
    readonly supabaseUrl: string;
    /** The anon key, under which the caller's own token asks whether they are an admin. */
    readonly anonKey: string;
    /** The service-role key: the user behind a token and the stored provider key. */
    readonly serviceRoleKey: string;
  }
  | { readonly kind: "not_configured" };

/** Reads `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY`, which the platform sets. */
export function readConfig(env: (name: string) => string | undefined): Config {
  const value = (name: string) => {
    const raw = env(name)?.trim();
    return raw === undefined || raw === "" ? null : raw;
  };
  const supabaseUrl = value("SUPABASE_URL");
  const anonKey = value("SUPABASE_ANON_KEY");
  const serviceRoleKey = value("SUPABASE_SERVICE_ROLE_KEY");
  if (supabaseUrl === null || anonKey === null || serviceRoleKey === null) {
    return { kind: "not_configured" };
  }
  return { kind: "configured", supabaseUrl, anonKey, serviceRoleKey };
}
