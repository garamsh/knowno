/**
 * The learner's side of one conversation, as the app's and the web's chat hold it: turns resent whole,
 * interim text dropped, a photo job waited for and then told in the learner's place, and a proposal
 * added through the commit route.
 */

import { sseEvents } from "../../../supabase/functions/assistant/providers.ts";
import type {
  Choice,
  Proposal,
} from "../../../supabase/functions/assistant/tools.ts";
import type { Row } from "./supabase.ts";

/** What the chat sends in the learner's place when a photo job is done, as both clients word it. */
export const JOB_DONE = "사진 읽기가 끝났어요. 이어서 해 주세요.";

/** Who wrote a message: the learner, the learner answering a question, or the chat itself. */
export type Origin = "say" | "answer" | "auto";

export type Reply = {
  text: string;
  /** The status lines that passed before the reply. */
  interim: string[];
  proposals: Proposal[];
  choice: Choice | null;
  job: { id: string; photos: number } | null;
  /** The turn's outcome as its `usage` event names it, or the refusal's code. */
  outcome: string;
  ms: number;
};

export type Exchange = {
  readonly origin: Origin;
  readonly text: string;
  readonly photos: number;
  readonly reply: Reply;
};

type Turn = Record<string, unknown>;

export class Chat {
  readonly exchanges: Exchange[] = [];
  readonly #turns: Turn[] = [];

  constructor(
    readonly handle: (request: Request) => Promise<Response>,
    /** Waits until the photo jobs' worker is done. */
    readonly worked: () => Promise<void>,
    readonly now: () => number,
  ) {}

  #post(path: string, body: unknown): Promise<Response> {
    return this.handle(
      new Request(`http://eval.invalid/assistant${path}`, {
        method: "POST",
        headers: { Authorization: "Bearer learner" },
        body: JSON.stringify(body),
      }),
    );
  }

  /** Sends [text] and, when the reply started a photo job, waits for it and tells 말랑이. */
  async send(
    text: string,
    origin: Origin,
    photos: readonly string[] = [],
  ): Promise<Reply> {
    this.#turns.push({
      role: "user",
      text,
      ...(photos.length > 0 && { photos }),
    });
    const started = this.now();
    const response = await this.#post("", {
      messages: this.#turns.slice(-40),
      context: { time_zone: "Asia/Seoul" },
    });
    const reply: Reply = {
      text: "",
      interim: [],
      proposals: [],
      choice: null,
      job: null,
      outcome: "",
      ms: 0,
    };
    if (!response.ok || response.body === null) {
      reply.outcome = `refused ${await response.text()}`;
    } else {
      for await (const { event, data } of sseEvents(response.body)) {
        apply(reply, event, JSON.parse(data));
      }
    }
    reply.text = reply.text.trim();
    reply.ms = Math.round(this.now() - started);
    this.exchanges.push({ origin, text, photos: photos.length, reply });
    this.#turns.push({
      role: "assistant",
      text: reply.text,
      ...(reply.proposals.length > 0 && { proposals: reply.proposals }),
      ...(reply.choice && { choice: reply.choice }),
      ...(reply.job && { job: reply.job }),
    });
    if (reply.job === null) return reply;
    await this.worked();
    return await this.send(JOB_DONE, "auto");
  }

  /** Adds [proposal] with every card checked, as the learner does; answers the note's id. */
  async add(proposal: Proposal): Promise<string> {
    const response = await this.#post("/commit", {
      proposal,
      checked: Object.fromEntries(
        proposal.groups.map((
          group,
        ) => [group.id, group.cards.map((card) => card.id)]),
      ),
    });
    const body = await response.json();
    if (!response.ok) {
      throw new Error(`the commit answered ${JSON.stringify(body)}`);
    }
    return body.deck.id;
  }

  /** Every proposal of the conversation in its last version, in the order they were shown. */
  get proposals(): Proposal[] {
    const last = new Map<string, Proposal>();
    for (const { reply } of this.exchanges) {
      for (const proposal of reply.proposals) last.set(proposal.id, proposal);
    }
    return [...last.values()];
  }
}

function apply(reply: Reply, event: string, data: Row): void {
  switch (event) {
    case "text":
      reply.text += String(data.delta);
      return;
    case "interim":
      if (reply.text.trim() !== "") reply.interim.push(reply.text.trim());
      reply.text = "";
      return;
    case "proposal": {
      const proposal = data as unknown as Proposal;
      const at = reply.proposals.findIndex((one) => one.id === proposal.id);
      if (at === -1) reply.proposals.push(proposal);
      else reply.proposals[at] = proposal;
      return;
    }
    case "choice":
      reply.choice = data as unknown as Choice;
      return;
    case "job":
      reply.job = { id: String(data.id), photos: Number(data.photos) };
      return;
    case "usage":
      reply.outcome = String(data.outcome);
      return;
  }
}
