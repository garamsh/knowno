/** The eval's money: a ledger file every call is written into before it is sent, and its cap. */

/** What a provider bills a model, in USD a token, and in USD a web search. */
export type Price = {
  readonly input: number;
  readonly output: number;
  readonly cacheRead: number;
  readonly cacheWrite: number;
  readonly search: number;
};

/** What one call used, as OpenRouter reported it; the cached tokens are part of `input`. */
export type Tokens = {
  readonly input: number;
  readonly output: number;
  readonly cacheRead: number;
  readonly cacheWrite: number;
  readonly searches: number;
};

/** What [tokens] cost at [price]. */
export function costOf(price: Price, tokens: Tokens): number {
  const plain = tokens.input - tokens.cacheRead - tokens.cacheWrite;
  return plain * price.input + tokens.cacheRead * price.cacheRead +
    tokens.cacheWrite * price.cacheWrite + tokens.output * price.output +
    tokens.searches * price.search;
}

/** One call's line: `usd` is its worst case until it is settled, and then what it cost. */
type Entry = { at: string; note: string; usd: number; settled: boolean };

/** The file the ledger is kept in; `write` replaces it whole. */
export type LedgerFile = {
  readonly read: () => string | null;
  readonly write: (text: string) => void;
};

/**
 * The money spent over every run. A call is reserved at its worst case and written down before it is
 * sent, so calls running at once and a run that dies cannot pass the cap: an unsettled line counts
 * whole.
 */
export class Ledger {
  readonly #entries: Entry[];

  constructor(
    readonly file: LedgerFile,
    readonly capUsd: number,
    readonly now: () => Date,
  ) {
    const text = file.read();
    const kept: unknown = text === null ? [] : JSON.parse(text);
    if (!Array.isArray(kept) || !kept.every(isEntry)) {
      throw new Error("the ledger is not a list of {at, note, usd, settled}");
    }
    this.#entries = kept;
  }

  /** Every line's money, an unsettled call at its worst case. */
  get spentUsd(): number {
    return this.#entries.reduce((sum, entry) => sum + entry.usd, 0);
  }

  /** Reserves [worstUsd] for a call, or answers null when the cap could be passed. */
  reserve(note: string, worstUsd: number): ((usd: number) => void) | null {
    if (this.spentUsd + worstUsd > this.capUsd) return null;
    const entry: Entry = {
      at: this.now().toISOString(),
      note,
      usd: worstUsd,
      settled: false,
    };
    this.#entries.push(entry);
    this.#save();
    return (usd) => {
      entry.usd = usd;
      entry.settled = true;
      this.#save();
    };
  }

  #save(): void {
    this.file.write(JSON.stringify(this.#entries, null, 1) + "\n");
  }
}

function isEntry(value: unknown): value is Entry {
  return typeof value === "object" && value !== null && "at" in value &&
    typeof value.at === "string" && "note" in value &&
    typeof value.note === "string" && "usd" in value &&
    typeof value.usd === "number" && value.usd >= 0 && "settled" in value &&
    typeof value.settled === "boolean";
}
