/**
 * The photo of a step as a provider is given it (ADR 0346): its pixels, their colours and its
 * orientation alone, at an address of Storage. A photo that holds nothing else is given as its owner
 * uploaded it; of any other a copy is made, and the upload is never changed.
 */

import { type SupabaseDeps, SupabaseError } from "../_shared/auth.ts";
import { imageTypeOf, pixelsOnly } from "../_shared/pixels.ts";
import {
  copyName,
  deleteObjects,
  photoUrl,
  type Step,
  storeObject,
  uploadName,
} from "./jobs.ts";
import { fetchFailed } from "./providers.ts";

/** How long Storage may take over one photo: to give it, and to store its copy and sign it. */
export const PREPARE_LIMIT_MS = 15_000;
/** How long Storage may take to delete a copy, a time of its own: one is dropped after the other ran out. */
export const DROP_LIMIT_MS = 5_000;

/** The deps of preparing a photo. */
export type PhotoDeps = {
  readonly supabase: SupabaseDeps;
  readonly timeout: (ms: number) => AbortSignal;
};

/** Where a provider fetches a photo, and whether that is a copy, to be deleted once it is read. */
export type ShownPhoto = { readonly address: string; readonly copied: boolean };

/** Settles once the photo now in memory is out of it. */
let last: Promise<void> = Promise.resolve();

/**
 * Runs [task] once every one before it has ended: the function's worker is shared by every job and
 * conversation, and holds one photo of this file's at a time however many jobs run in it.
 */
function alone<T>(task: () => Promise<T>): Promise<T> {
  const turn = last.then(task);
  // The result is not kept: it may be a photo.
  last = turn.then(() => {}, () => {});
  return turn;
}

/** The file at [address], as Storage gives it. Throws [SupabaseError] when it does not. */
async function fileAt(
  address: string,
  deps: PhotoDeps,
  signal: AbortSignal,
): Promise<Uint8Array> {
  try {
    const response = await deps.supabase.fetch(address, { signal });
    if (response.ok) return new Uint8Array(await response.arrayBuffer());
    await response.body?.cancel();
    throw new SupabaseError(`storage answered ${response.status}`);
  } catch (error) {
    if (!fetchFailed(error)) throw error;
    throw new SupabaseError("storage gave no photo", { cause: error });
  }
}

const same = (a: Uint8Array, b: Uint8Array) =>
  a.length === b.length && a.every((byte, at) => byte === b[at]);

/**
 * [step]'s photo as its provider is given it, or null when Storage holds no such photo or its parts
 * cannot be told apart. [late] says, once the photos before it are done, whether the step has too
 * little time left to read it. Throws [SupabaseError], leaving no copy Storage would delete, when [late] or when
 * Storage fails.
 */
export function shownPhoto(
  step: Step,
  deps: PhotoDeps,
  late: () => boolean,
): Promise<ShownPhoto | null> {
  return alone(async () => {
    if (late()) throw new SupabaseError("storage took the step's time");
    const signal = deps.timeout(PREPARE_LIMIT_MS);
    const upload = await photoUrl(
      uploadName(step.userId, step.photoId),
      deps.supabase,
      signal,
    );
    if (upload === null) return null;
    const file = await fileAt(upload, deps, signal);
    const type = imageTypeOf(file);
    const pixels = type && pixelsOnly(file, type);
    if (!type || !pixels) return null;
    if (same(file, pixels)) return { address: upload, copied: false };
    const name = copyName(step.userId, step.photoId);
    try {
      await storeObject(name, pixels, type, deps.supabase, signal);
      const address = await photoUrl(name, deps.supabase, signal);
      if (address === null) throw new SupabaseError("storage kept no copy");
      return { address, copied: true };
    } catch (error) {
      // A copy Storage stored without saying so. Where it cannot be deleted now, the job's end does.
      await dropCopy(step, deps).catch((cause: unknown) => {
        if (!(cause instanceof SupabaseError)) throw cause;
      });
      throw error;
    }
  });
}

/**
 * The pixels, colours and orientation of the photo at [address], null when they cannot be had or
 * when, once the photos before it are done, it is [late].
 */
export function pixelsAt(
  address: string,
  deps: PhotoDeps,
  late: () => boolean,
): Promise<Uint8Array | null> {
  return alone(async () => {
    if (late()) return null;
    try {
      const file = await fileAt(address, deps, deps.timeout(PREPARE_LIMIT_MS));
      const type = imageTypeOf(file);
      return type && pixelsOnly(file, type);
    } catch (error) {
      if (!(error instanceof SupabaseError)) throw error;
      return null;
    }
  });
}

/** Deletes the copy of [step]'s photo; one never made is no failure. */
export function dropCopy(step: Step, deps: PhotoDeps): Promise<void> {
  return deleteObjects(
    [copyName(step.userId, step.photoId)],
    deps.supabase,
    deps.timeout(DROP_LIMIT_MS),
  );
}
