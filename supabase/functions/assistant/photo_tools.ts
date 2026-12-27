/**
 * The chat's photos (ADR 0198, ADR 0301): a job started over the photos a message attached, before
 * any model call, and what the latest job read handed to the model; and the tools that read a job
 * again and cancel it. A started job is shown to the user, whose client polls it; the photos are
 * read by the worker, not in the message.
 */

import {
  type SupabaseDeps,
  SupabaseError,
  type UserId,
} from "../_shared/auth.ts";
import { type IdSource, uuidV7 } from "../_shared/cards.ts";
import {
  cancelJob,
  clearJob,
  type Job,
  readJob,
  type Started,
  startJob,
  UNSURE_HEADING,
} from "./jobs.ts";
import { type Incoming, sinceJob } from "./history.ts";
import type { Ran } from "./tools.ts";

/** The most characters of readings one `read_photo_job` answers; at least one photo's is answered. */
export const READ_PAGE = 60_000;
/**
 * The most characters of readings a message carries by itself once 말랑이 has replied to them; the
 * rest waits behind `read_photo_job`. Whole in every message, ten photos spent a day's tokens in six.
 */
export const LATER_PAGE = 12_000;

/** What the photos of one message need: whose they are, and how to reach the database and the work. */
export type PhotoContext = {
  readonly userId: UserId;
  readonly supabase: SupabaseDeps;
  readonly ids: IdSource;
  /** Asks for the worker; answers whether it started. */
  readonly kick: () => Promise<boolean>;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

const refuse = (message: string): Ran => ({
  content: message,
  isError: true,
  shown: null,
});

const NO_JOB =
  "There is no photo job of the user's with that id: use the job_id the app's notes name.";

function jobIdOf(args: Record<string, unknown>): string | null {
  const id = typeof args.job_id === "string" ? args.job_id.toLowerCase() : "";
  return UUID.test(id) ? id : null;
}

/** A job's counts by photo status. */
function counts(job: Job): Record<string, number> {
  const count = (status: string) =>
    job.photos.filter((photo) => photo.status === status).length;
  return {
    photos: job.photos.length,
    read: count("read"),
    queued: count("queued"),
    failed: count("failed"),
    skipped: count("skipped"),
    cancelled: count("cancelled"),
  };
}

/** What a message's photos came to before 말랑이 is asked (ADR 0301). */
export type Attended =
  /** They are being read: the message ends with the job, and the next one brings what was read. */
  | { readonly kind: "started"; readonly id: string; readonly photos: number }
  /** What each photo job read, by its id, and why the unread photos are not being read. */
  | {
    readonly kind: "read";
    readonly jobs: ReadonlyMap<string, string>;
    /** Whether they name a part that could not be read, which the user is still to be told. */
    readonly untold: boolean;
    readonly refused: string | null;
  };

/** The refusals that asking again does not change: the photos are gone, or were never there. */
const LASTING: ReadonlySet<Started> = new Set(["bad_photos", "missing_photos"]);

const REFUSED: Readonly<Record<Exclude<Started, "started">, string>> = {
  busy:
    "They wait, for earlier photos are still being read: tell the user, and they are read when the user next writes after that.",
  rate_limited:
    "They were not read: the user's tokens for today are spent. Tell the user they can be read tomorrow.",
  bad_photos: "They were not read: ask the user to attach them again.",
  missing_photos: "They were not read: ask the user to attach them again.",
  unavailable:
    "They could not be read just now: tell the user to try again later.",
  not_configured:
    "They could not be read just now: tell the user to try again later.",
};

/**
 * Starts reading the photos of [incoming] no job reads yet, with what the user wrote beside them as
 * the job's instructions; or, with none to read, answers what the latest job read, for the model's
 * call. Neither needs a model: a job left to one was started twice, or not at all.
 */
export async function attendPhotos(
  incoming: Pick<Incoming, "jobs" | "unread" | "turns">,
  context: PhotoContext,
): Promise<Attended> {
  let refused: string | null = null;
  if (incoming.unread !== null) {
    const { photos, text } = incoming.unread;
    const id = uuidV7(context.ids);
    const started = await unlessDown(
      startJob(context.userId, id, photos, text.trim(), context.supabase),
      "unavailable" as const,
    );
    if (started === "started") {
      // A worker that does not start now is asked again by the client's next poll of the job.
      await context.kick();
      return { kind: "started", id, photos: photos.length };
    }
    refused = incoming.unread.answered && LASTING.has(started)
      ? "They were not read."
      : REFUSED[started];
  }
  const latest = incoming.jobs.at(-1);
  const jobs = new Map<string, string>();
  let untold = false;
  if (latest !== undefined) {
    const job = await unlessDown(
      readJob(context.userId, latest, context.supabase),
      undefined,
    );
    if (job !== undefined) {
      const { fresh } = sinceJob(incoming, latest);
      const read = whatWasRead(latest, job, fresh);
      jobs.set(latest, read.note);
      untold = fresh && read.unsure;
    }
  }
  return { kind: "read", jobs, untold, refused };
}

/** [answer], or [down] when Supabase did not give it. */
async function unlessDown<T, D>(answer: Promise<T>, down: D): Promise<T | D> {
  try {
    return await answer;
  } catch (error) {
    if (error instanceof SupabaseError) return down;
    throw error;
  }
}

/** The heading's line. `\W` would take Korean letters for marks, and the page before it with them. */
const UNSURE = new RegExp(`^[ \\t#*_]*${UNSURE_HEADING}[ \\t:*_]*$`, "im");

/** [reading] without its last section, and the places that section says could not be read for sure. */
function unsureOf(reading: string): { text: string; unsure: string[] } {
  const heading = reading.match(UNSURE);
  if (heading?.index === undefined) return { text: reading, unsure: [] };
  return {
    text: reading.slice(0, heading.index).trimEnd(),
    unsure: reading.slice(heading.index + heading[0].length).split("\n")
      .map((line) => line.replace(/^[\s\-*•]+/, "").trim())
      .filter((line) =>
        /[\p{L}\p{N}]{2}/u.test(line) && !/^(none|없음)[ .]*$/i.test(line)
      ),
  };
}

/**
 * The app's note of the photo job [id]: what was read of its photos, up to a page, a shorter one
 * once 말랑이 has replied to them. What could not be read is to be told while it is [fresh], in the
 * first reply, and is afterwards named as told: left to the model, it was dropped without a word.
 */
function whatWasRead(
  id: string,
  job: Job | null,
  fresh: boolean,
): { note: string; unsure: boolean } {
  if (job === null) {
    return {
      note:
        `Photo job ${id}: what it read is no longer kept. Ask the user to attach the photos again if you need them.`,
      unsure: false,
    };
  }
  if (job.status === "running") {
    const { photos, queued } = counts(job);
    return {
      note:
        `Photo job ${id} is still reading: ${queued} of ${photos} photos are left. Tell the user; what it read comes once it is done.`,
      unsure: false,
    };
  }
  const { readings, next } = page(job, 1, fresh ? READ_PAGE : LATER_PAGE);
  const last = job.photos.at(-1)?.position;
  const read = readings.map((one) => ({ ...one, ...unsureOf(one.text) }));
  const unsure = read.flatMap(({ photo, unsure }) =>
    unsure.map((place) => `- photo ${photo}: ${place}`)
  );
  const unread = job.photos.filter((photo) => photo.reading === null);
  const note = [
    `What was read of the user's photos, photo job ${id}:`,
    ...read.map(({ photo, cut, text }) =>
      `Photo ${photo}${cut ? ", read only in part" : ""}:\n${text}`
    ),
    ...(unsure.length === 0 ? [] : [
      `${
        fresh
          ? "Could not be read for sure, and the user does not know it yet. Give it one short sentence in this reply: where on the page it is, what it is about by its topic, and that they can type it for you to add. With ask_choice, that sentence goes in unread and nowhere else, and the question goes by the learner's marks as ever"
          : "Could not be read for sure, as the user was told; do not say it again. Make no card of it unless they typed it"
      }:\n${unsure.join("\n")}`,
    ]),
    ...(unread.length === 0 ? [] : [
      `Not read: ${
        unread.map((photo) => `photo ${photo.position} (${photo.status})`)
          .join(", ")
      }. A skipped photo was left unread because the user's allowance ran out.`,
    ]),
    ...(next === null ? [] : [
      `Photos ${next} to ${last} are read too and not given here. Before making cards of the rest, or of anything not above, call read_photo_job with from ${next}.`,
    ]),
  ].join("\n\n");
  return { note, unsure: unsure.length > 0 };
}

type Reading = { photo: number; cut: boolean; text: string };

/** The readings of [job] from position [from] that fit [most] characters, and the first that does not. */
function page(job: Job, from: number, most: number) {
  const readings: Reading[] = [];
  let size = 0;
  for (const photo of job.photos) {
    if (photo.position < from || photo.reading === null) continue;
    const length = [...photo.reading].length;
    if (readings.length > 0 && size + length > most) {
      return { readings, next: photo.position };
    }
    readings.push({
      photo: photo.position,
      cut: photo.cut === true,
      text: photo.reading,
    });
    size += length;
  }
  return { readings, next: null };
}

/** A job's progress and what was read of its photos from position [from], a page at a time. */
export async function readPhotoJob(
  args: Record<string, unknown>,
  context: PhotoContext,
): Promise<Ran> {
  const jobId = jobIdOf(args);
  if (jobId === null) return refuse(NO_JOB);
  const from = args.from ?? 1;
  if (typeof from !== "number" || !Number.isSafeInteger(from) || from < 1) {
    return refuse("from is the position of the first photo to read, from 1.");
  }
  const job = await readJob(context.userId, jobId, context.supabase);
  if (job === null) return refuse(NO_JOB);
  const { readings, next } = page(job, from, READ_PAGE);
  return {
    content: {
      job_id: jobId,
      status: job.status,
      ...counts(job),
      readings,
      next_from: next,
      note: job.status === "running"
        ? "Some photos are still being read: tell the user, and read the job again once it is done."
        : "A photo cut true was read only in part. Failed or skipped photos were not read; skipped ones because the user's allowance ran out.",
    },
    isError: false,
    shown: null,
  };
}

/**
 * Cancels a running job: its photos not yet read are not read, and the job's photos are deleted.
 * What was read stays.
 */
export async function cancelPhotoJob(
  args: Record<string, unknown>,
  context: PhotoContext,
): Promise<Ran> {
  const jobId = jobIdOf(args);
  if (jobId === null) return refuse(NO_JOB);
  const status = await cancelJob(context.userId, jobId, context.supabase);
  if (status === null) return refuse(NO_JOB);
  if (status === "cancelled") {
    await clearJob(context.userId, jobId, context.supabase);
  }
  return { content: { job_id: jobId, status }, isError: false, shown: null };
}
