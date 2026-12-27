import "server-only";

import { readEngineModule } from "@/design/markup-engine-server";
import init, {
  type EngineError,
  type FuzzedReviewRecord,
  memoryRetrievability,
  type ModelChange,
  type Schedule,
  schedule,
} from "@/design/engine-wasm/knowno_engine_wasm.js";

// The engine on the server, which computes every card's memory from its answers (ADR 0287): the
// same WebAssembly module the browser runs, instantiated once per server process from its file's
// bytes, which the build traces into the standalone output and every serverless function.

export type { EngineError, FuzzedReviewRecord, ModelChange, Schedule };

let loaded: Promise<void> | undefined;

/** Loads the engine once per server process; a failed load is tried again by the next call. */
export function loadServerEngine(): Promise<void> {
  loaded ??= Promise.resolve()
    .then(() => init({ module_or_path: readEngineModule() }))
    .then(
      () => undefined,
      (error: unknown) => {
        loaded = undefined;
        throw error;
      },
    );
  return loaded;
}

/**
 * Loads the engine for a page, or the failure the page shows in place of what it could not read
 * when the module cannot load.
 */
export async function readyServerEngine(): Promise<{ ready: true } | { failure: "failed" }> {
  try {
    await loadServerEngine();
    return { ready: true };
  } catch {
    return { failure: "failed" };
  }
}

/**
 * The memory and due time of a card with [answers], every one it has, oldest first, under
 * [models], every change of its account's model; null without an answer, or the engine's typed
 * `EngineError` for answers it refuses. The engine must be loaded.
 */
export function scheduleOf(
  answers: FuzzedReviewRecord[],
  models: ModelChange[],
): { schedule: Schedule | null } | { error: EngineError } {
  const outcome = schedule(answers, models);
  return "error" in outcome ? { error: outcome.error } : { schedule: outcome.ok };
}

/**
 * The probability of recall at [now] of a card of [memory], or the engine's typed `EngineError`.
 * The engine must be loaded.
 */
export function recallAt(
  memory: Schedule["memory"],
  now: number,
): { recall: number } | { error: EngineError } {
  const outcome = memoryRetrievability(memory, toSeconds(now));
  return "error" in outcome ? { error: outcome.error } : { recall: outcome.ok };
}

/** [milliseconds] in the engine's whole seconds, truncated as the phone truncates them. */
export function toSeconds(milliseconds: number): bigint {
  return BigInt(Math.trunc(milliseconds / 1000));
}

/** The engine's [seconds] in milliseconds. */
export function toMilliseconds(seconds: bigint): number {
  return Number(seconds) * 1000;
}
