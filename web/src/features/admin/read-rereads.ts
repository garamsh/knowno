import "server-only";

import { classifyFailure, requestTimeoutMs } from "@/supabase/failure";
import { field, parseTime } from "@/supabase/row";
import { createClient } from "@/supabase/server";

import {
  type AdminRead,
  parsePlanId,
  parseProvider,
  type PlanId,
  type Provider,
} from "./read-admin";

/** Whether a plan may read a photo again, and how often; a null limit is none. */
export type RereadTerms = {
  plan: PlanId;
  open: boolean;
  monthLimit: number | null;
  dayLimit: number | null;
  setByEmail: string | null;
  setAt: number;
};

/** The one model that reads photos again, and whether it has a price. */
export type RereadModel = {
  provider: Provider;
  model: string;
  priced: boolean;
  setByEmail: string | null;
  setAt: number;
};

/** Every plan's reread terms and the reread model. */
export type RereadSettings = { terms: RereadTerms[]; model: RereadModel };

/** The rows [name] answers, or `missing` where this server has no such function. */
async function rows(
  name: "admin_reread_terms" | "admin_reread_model",
): Promise<AdminRead<unknown[]> | "missing"> {
  const supabase = await createClient();
  const result = await supabase.rpc(name).abortSignal(AbortSignal.timeout(requestTimeoutMs));
  if (result.error) {
    // PostgREST's code for a function it does not have.
    if (result.error.code === "PGRST202") return "missing";
    return { failure: classifyFailure(result.error, result.status) };
  }
  const data: unknown = result.data;
  return Array.isArray(data) ? { data } : { failure: "unreadable" };
}

/** Who set a row and when, or null where either cannot be read. */
function setter(row: unknown): { setByEmail: string | null; setAt: number } | null {
  const setByEmail = field(row, "set_by_email");
  const setAt = parseTime(field(row, "set_at"));
  if (setByEmail !== null && typeof setByEmail !== "string") return null;
  return setAt === null ? null : { setByEmail, setAt };
}

function parseTerms(row: unknown): RereadTerms | null {
  const plan = parsePlanId(field(row, "plan"));
  const open = field(row, "open");
  const month = field(row, "month_limit");
  const day = field(row, "day_limit");
  const set = setter(row);
  if (plan === null || typeof open !== "boolean" || set === null) return null;
  if (month !== null && typeof month !== "number") return null;
  if (day !== null && typeof day !== "number") return null;
  return { plan, open, monthLimit: month, dayLimit: day, ...set };
}

function parseModel(row: unknown): RereadModel | null {
  const provider = parseProvider(field(row, "provider"));
  const model = field(row, "model");
  const priced = field(row, "priced");
  const set = setter(row);
  if (provider === null || typeof model !== "string" || model === "") return null;
  return typeof priced === "boolean" && set !== null ? { provider, model, priced, ...set } : null;
}

/**
 * The reread settings, or null on a server without their functions, so the page leaves their
 * section out until that server is deployed.
 */
export async function readRereadSettings(): Promise<AdminRead<RereadSettings | null>> {
  const [terms, model] = await Promise.all([
    rows("admin_reread_terms"),
    rows("admin_reread_model"),
  ]);
  if (terms === "missing" || model === "missing") return { data: null };
  if ("failure" in terms) return terms;
  if ("failure" in model) return model;
  const parsedTerms = terms.data.map(parseTerms).filter((row) => row !== null);
  const parsedModel = parseModel(model.data[0]);
  if (parsedTerms.length !== terms.data.length || parsedModel === null) {
    return { failure: "unreadable" };
  }
  return { data: { terms: parsedTerms, model: parsedModel } };
}
