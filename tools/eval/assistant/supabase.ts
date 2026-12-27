/**
 * The Supabase the function talks to in the eval: Auth, PostgREST, the assistant's database functions
 * and Storage in memory, for one signed-in learner. The function's own code runs over it unchanged.
 */

import { FORMS } from "../../../supabase/functions/_shared/card_forms.ts";
import { SEED } from "../../../supabase/functions/_shared/card_forms_seed.ts";
import type { Configuration } from "../../../supabase/functions/assistant/supabase.ts";

export const URL_BASE = "http://supabase.eval.invalid";
export const LEARNER = "00000000-0000-4000-8000-00000000000a";

export type Row = Record<string, unknown>;

type Photo = {
  position: number;
  photo_id: string;
  status: string;
  attempts: number;
  cut: boolean | null;
  reading: string | null;
};
type Job = { status: string; instructions: string; photos: Photo[] };

const json = (value: unknown, status = 200, headers = {}) =>
  Response.json(value, { status, headers });

/** Whether [row] passes PostgREST's filters of [params]: `eq`, `lt`, `in` and `is.null` on its columns. */
function matches(row: Row, params: URLSearchParams): boolean {
  for (const [key, filter] of params) {
    if (["select", "order", "limit", "offset"].includes(key)) continue;
    // A filter on an embedded table does not choose the row.
    if (key.includes(".")) continue;
    const value = row[key] ?? null;
    if (filter === "is.null") {
      if (value !== null) return false;
    } else if (filter.startsWith("eq.")) {
      if (String(value) !== filter.slice(3)) return false;
    } else if (filter.startsWith("lt.")) {
      if (String(value) >= filter.slice(3)) return false;
    } else if (filter.startsWith("in.(")) {
      if (!filter.slice(4, -1).split(",").includes(String(value))) return false;
    } else throw new Error(`the eval's Supabase has no filter ${filter}`);
  }
  return true;
}

export class EvalSupabase {
  readonly decks: Row[] = [];
  readonly cards: Row[] = [];
  /** Each stored card the learner answered "Don't know", by id, and how often. */
  readonly missed = new Map<string, number>();
  readonly #uploads = new Map<string, string>();
  readonly #jobs = new Map<string, Job>();
  readonly #queue: { job: string; photo: Photo }[] = [];
  readonly #steps: { job: string; photo: Photo }[] = [];
  /** Runs the function's worker route, as the platform does when the function asks for it. */
  work: (request: Request) => Promise<Response> = () =>
    Promise.reject(new Error("no worker is attached"));

  /** [reader] is what the configuration has read photos, when not its own model. */
  constructor(
    readonly configuration: Configuration,
    readonly reader: { model: string; effort: string } = configuration,
  ) {}

  /** Uploads a photo, a data address, as the client does before it sends a message. */
  upload(dataUrl: string): string {
    const id = crypto.randomUUID();
    this.#uploads.set(id, dataUrl);
    return id;
  }

  /** The bytes behind an address this Storage signed. */
  signedPhoto(address: string): string {
    const id = new URL(address).pathname.split("/").at(-1) ?? "";
    const photo = this.#uploads.get(id);
    if (photo === undefined) throw new Error("no photo is at that address");
    return photo;
  }

  job(id: string): Job | undefined {
    return this.#jobs.get(id);
  }

  /** Every reading the jobs kept, in order. */
  get readings(): string[] {
    return [...this.#jobs.values()].flatMap((job) =>
      job.photos.flatMap((photo) => photo.reading ?? [])
    );
  }

  readonly fetch: typeof fetch = async (input, init) => {
    const url = new URL(String(input));
    const method = init?.method ?? "GET";
    const body: unknown = typeof init?.body === "string"
      ? JSON.parse(init.body)
      : undefined;
    const path = url.pathname;
    if (path === "/auth/v1/user") return json({ id: LEARNER });
    if (path === "/functions/v1/assistant/jobs/work") {
      return await this.work(new Request(url, init));
    }
    if (path.startsWith("/storage/v1/object/sign/assistant-photos/")) {
      const name = path.split("/assistant-photos/")[1] ?? "";
      // The function fetches a photo it turns, by the address signed for it.
      if (method === "GET") return await fetch(this.signedPhoto(url.href));
      return this.#uploads.has(name.split("/")[1] ?? "")
        ? json({ signedURL: `/object/sign/assistant-photos/${name}` })
        : json({ error: "not_found" }, 400);
    }
    // The photos stay: the eval's process ends with them.
    if (path === "/storage/v1/object/assistant-photos") return json([]);
    const rpc = path.match(/^\/rest\/v1\/rpc\/(.+)$/)?.[1];
    if (rpc !== undefined) return this.#rpc(rpc, (body ?? {}) as Row);
    const table = path.match(/^\/rest\/v1\/(decks|cards)$/)?.[1];
    if (table !== undefined) {
      return this.#rest(
        table === "decks" ? this.decks : this.cards,
        url.searchParams,
        method,
        body,
      );
    }
    throw new Error(`the eval's Supabase has no ${method} ${path}`);
  };

  #rest(
    rows: Row[],
    params: URLSearchParams,
    method: string,
    body: unknown,
  ): Response {
    if (method === "POST") {
      rows.push(
        ...(body as Row[]).map((row) => ({
          deleted_at: null,
          publication: null,
          ...row,
        })),
      );
      return new Response(null, { status: 201 });
    }
    const found = rows.filter((row) => matches(row, params));
    if (method === "PATCH") {
      for (const row of found) Object.assign(row, body);
      return json(found.map((row) => ({ id: row.id })));
    }
    if (method !== "GET") throw new Error(`no ${method} on a table`);
    const offset = Number(params.get("offset") ?? 0);
    const page = found.slice(
      offset,
      offset + Number(params.get("limit") ?? found.length),
    );
    const columns = (params.get("select") ?? "").split(",");
    return json(
      page.map((row) =>
        Object.fromEntries(
          columns.map((column) =>
            column === "cards(count)"
              ? ["cards", [{
                count: this.cards.filter((card) =>
                  card.deck_id === row.id && card.deleted_at === null
                ).length,
              }]]
              : [column, row[column] ?? null]
          ),
        )
      ),
      200,
      { "Content-Range": `${offset}-${offset + page.length}/${found.length}` },
    );
  }

  #rpc(name: string, body: Row): Response {
    const { configuration } = this;
    const served = {
      plan: "pro",
      configuration_id: configuration.id,
      provider: configuration.provider,
      model: configuration.model,
      reasoning_effort: configuration.effort,
    };
    switch (name) {
      case "user_suspended":
        return json(false);
      case "card_form_skills":
        return json(
          FORMS.map((form, index) => ({
            form,
            version_id: index + 1,
            ...SEED[form],
          })),
        );
      case "begin_assistant_message":
        return json([{
          ...served,
          prompt_version_id: configuration.promptVersionId,
          prompt: configuration.prompt,
          web_search: configuration.webSearch,
          max_searches: configuration.maxSearches,
          available: true,
          token_budget: null,
          tokens_used: 0,
          busy: false,
          allowed: true,
          message_id: 1,
        }]);
      case "finish_assistant_message":
      case "mark_assistant_job_cleared":
        return new Response(null, { status: 204 });
      case "assistant_jobs_to_clear":
      case "assistant_unread_photos":
        return json([]);
      case "assistant_study_record":
        return json(this.#studyRecord(body));
      case "start_assistant_job": {
        const id = String(body.job_id);
        const photos = (body.photo_ids as string[]).map((photo_id, index) => ({
          position: index + 1,
          photo_id,
          status: "queued",
          attempts: 0,
          cut: null,
          reading: null,
        }));
        this.#jobs.set(id, {
          status: "running",
          instructions: String(body.instructions),
          photos,
        });
        this.#queue.push(...photos.map((photo) => ({ job: id, photo })));
        return json([{ outcome: "started" }]);
      }
      case "next_assistant_job_step": {
        const next = this.#queue.shift();
        if (next === undefined) return json([{ outcome: "empty", pending: 0 }]);
        next.photo.attempts++;
        this.#steps.push(next);
        return json([{
          ...served,
          model: this.reader.model,
          reasoning_effort: this.reader.effort,
          outcome: "step",
          step_id: this.#steps.length,
          job_id: next.job,
          user_id: LEARNER,
          photo_id: next.photo.photo_id,
          photo_position: next.photo.position,
          attempt: next.photo.attempts,
          instructions: this.#jobs.get(next.job)?.instructions ?? "",
        }]);
      }
      case "finish_assistant_job_step": {
        const step = this.#steps[Number(body.step_id) - 1];
        const job = step === undefined ? undefined : this.#jobs.get(step.job);
        if (step === undefined || job === undefined) return json({}, 404);
        const read = body.outcome === "ok" || body.outcome === "cut";
        // A failed read is not retried: the eval counts it as the model's.
        step.photo.status = read ? "read" : "failed";
        step.photo.reading = read ? String(body.reading) : null;
        step.photo.cut = read ? body.outcome === "cut" : null;
        if (job.photos.every((photo) => photo.status !== "queued")) {
          job.status = "done";
        }
        return json([{
          photo_status: step.photo.status,
          job_status: job.status,
        }]);
      }
      case "cancel_assistant_job": {
        const job = this.#jobs.get(String(body.job_id));
        return json(job === undefined ? null : job.status);
      }
      case "assistant_job": {
        const job = this.#jobs.get(String(body.job_id));
        const at = new Date(0).toISOString();
        return json(
          job === undefined ? [] : [{
            status: job.status,
            created_at: at,
            finished_at: job.status === "running" ? null : at,
            last_step_at: at,
            photos: job.photos,
          }],
        );
      }
    }
    throw new Error(`the eval's Supabase has no function ${name}`);
  }

  #studyRecord(body: Row) {
    const wanted = (row: Row) =>
      row.deleted_at === null &&
      (body.deck_id === null || row.deck_id === body.deck_id);
    const missed = this.cards.filter((card) =>
      wanted(card) && this.missed.has(String(card.id))
    ).map((card) => ({
      ...card,
      misses: this.missed.get(String(card.id)) ?? 0,
      answers: 10,
    })).sort((a, b) => b.misses - a.misses);
    return {
      decks: this.decks.filter((deck) =>
        body.deck_id === null || deck.id === body.deck_id
      ).map((deck) => {
        const held = this.cards.filter((card) => card.deck_id === deck.id);
        const misses = held.reduce(
          (sum, card) => sum + (this.missed.get(String(card.id)) ?? 0),
          0,
        );
        return {
          id: deck.id,
          name: deck.name,
          new: 0,
          learning: held.length,
          mastered: 0,
          due: 0,
          answers: held.length * 10,
          known: held.length * 10 - misses,
        };
      }),
      missed,
    };
  }
}
