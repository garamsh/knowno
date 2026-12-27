/**
 * OpenRouter's responses endpoint without a model, to run the eval end to end unpaid: a photo is read
 * as a fixed page, what was read is asked about, and anything else is answered with a card.
 */

type Json = Record<string, unknown>;

const USAGE = {
  input_tokens: 10_000,
  output_tokens: 200,
  input_tokens_details: { cached_tokens: 8_000, cache_write_tokens: 1_000 },
  cost: 0.000305,
};

function streamed(output: Json[], text: string): Response {
  const events: Json[] = [
    ...(text === ""
      ? []
      : [{ type: "response.output_text.delta", delta: text }]),
    { type: "response.completed", response: { output, usage: USAGE } },
  ];
  return new Response(
    events.map((event) =>
      `event: ${event.type}\ndata: ${JSON.stringify(event)}\n\n`
    ).join("") + "data: [DONE]\n\n",
    { headers: { "Content-Type": "text/event-stream" } },
  );
}

const says = (text: string) =>
  streamed([{
    type: "message",
    role: "assistant",
    content: [{ type: "output_text", text }],
  }], text);

let calls = 0;
const uses = (name: string, args: unknown) =>
  streamed([{
    type: "function_call",
    call_id: `call_${++calls}`,
    name,
    arguments: JSON.stringify(args),
  }], "");

export function fakeOpenRouter(): typeof fetch {
  return (_input, init) => {
    const body = JSON.parse(String(init?.body));
    const input: Json[] = body.input;
    const last = input.at(-1) ?? {};
    const words = typeof last.content === "string" ? last.content : "";
    const answer = () => {
      if (body.tools.length === 0) {
        return says("Top edge: top\n\n# 쪽\n- 사과: apple");
      }
      if (last.type === "function_call_output") {
        return says("카드를 만들었어요.");
      }
      if (
        words.includes("What was read of the user's photos") &&
        !words.includes("Question shown to the user")
      ) {
        return uses("ask_choice", {
          prompt: "무엇을 만들까요?",
          options: ["표시한 것", "전부"],
        });
      }
      return uses("propose_deck", {
        name: "새 노트",
        groups: [{
          title: "전부",
          format: "text",
          cards: [{ front: "apple", back: "사과" }],
        }],
      });
    };
    return Promise.resolve(answer());
  };
}

/** A model's endpoints as OpenRouter lists them, one for each of [tags] at one price. */
export const listed = (tags: readonly string[]) => ({
  data: {
    endpoints: tags.map((tag) => ({
      tag,
      pricing: {
        prompt: "0.0000001",
        completion: "0.0000005",
        input_cache_read: "0.00000001",
        input_cache_write: "0.000000125",
      },
    })),
  },
});
