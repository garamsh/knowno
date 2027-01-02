/**
 * Scores two prompts by what is worth memorizing (ADR 0363): a person marks each card without
 * knowing its prompt, and this counts the marks. A page's answers, the items to memorize, are
 * written before any reply is read. Run it with --allow-read alone:
 *
 *     deno run --allow-read tools/eval/worth.ts <answers.json> <marks folder> <readings.json>
 *
 * A card's mark is `B <why>` for a wrong card, `W <why>` for one not worth memorizing, or the items
 * the learner recalls on it by their place in the page's answers, from 0, separated by commas. A
 * part of an item is the item with a letter, `3a`, its letters listed in the folder's `parts.txt`
 * as page, item and letters. `x<name>` is a fact the page teaches that its answers leave out. A
 * trailing `?` says the marker was unsure and counts for nothing.
 */

/** One reply: its page, prompt and round, what it cost, and its cards by number, in its order. */
export type Reading = {
  readonly page: string;
  readonly prompt: string;
  readonly round: number;
  readonly usd: number;
  readonly cards: readonly number[];
};

/** Every page's items, marks by card number, and the letters of the items marked in parts. */
export type Grades = {
  readonly items: Readonly<Record<string, readonly string[]>>;
  readonly marks: Readonly<Record<string, ReadonlyMap<number, string>>>;
  readonly parts: Readonly<
    Record<string, ReadonlyMap<number, readonly string[]>>
  >;
};

export type Worth = {
  readonly recalled: readonly number[];
  readonly wrong: number;
  /** The cards marked `W`, and those asking only what the reply's earlier cards asked. */
  readonly wasted: number;
};

/** What one reading's cards are worth. */
export function worthOf(reading: Reading, grades: Grades): Worth {
  const { page } = reading;
  const marks = grades.marks[page];
  const items = grades.items[page];
  if (marks === undefined || items === undefined) {
    throw new Error(`${page} has no marks or no answers`);
  }
  const asked = new Set<string>();
  let wrong = 0;
  let wasted = 0;
  for (const card of reading.cards) {
    const mark = marks.get(card)?.replace(/\?\s*$/, "").trim();
    if (!mark) throw new Error(`${page} card ${card} has no mark`);
    if (/^B\b/.test(mark)) {
      wrong++;
      continue;
    }
    if (/^W\b/.test(mark)) {
      wasted++;
      continue;
    }
    const atoms = mark.split(",").map((atom) => atom.trim());
    for (const atom of atoms) {
      const item = atom.match(/^(\d+)[a-z]?$/)?.[1];
      if (
        !/^x\S/.test(atom) &&
        (item === undefined || Number(item) >= items.length)
      ) {
        throw new Error(`${page} card ${card} has the unknown mark ${atom}`);
      }
    }
    // A whole item is all of its parts, so a part asked after its whole is asked again.
    const facts = atoms.flatMap((atom) =>
      grades.parts[page]?.get(Number(atom))?.map((letter) => atom + letter) ??
        [atom]
    );
    if (facts.every((fact) => asked.has(fact))) wasted++;
    for (const fact of facts) asked.add(fact);
  }
  const recalled = items.map((_, item) => item).filter((item) => {
    const letters = grades.parts[page]?.get(item);
    return letters?.every((letter) => asked.has(`${item}${letter}`)) ??
      asked.has(`${item}`);
  });
  return { recalled, wrong, wasted };
}

/** A prompt's readings together. */
export type Total = {
  readonly items: number;
  readonly recalled: number;
  /** The items two or more readings of the prompt missed. */
  readonly lost: number;
  readonly wrong: number;
  readonly wasted: number;
  readonly cards: number;
  readonly usdPerReading: number;
  readonly recalledOn: Readonly<Record<string, number>>;
};

export function totalOf(
  prompt: string,
  readings: readonly Reading[],
  grades: Grades,
): Total {
  const own = readings.filter((reading) => reading.prompt === prompt);
  if (own.length === 0) throw new Error(`no reading of ${prompt}`);
  const scored = own.map((reading) => ({
    reading,
    worth: worthOf(reading, grades),
  }));
  const sum = (of: (one: (typeof scored)[number]) => number) =>
    scored.reduce((total, one) => total + of(one), 0);
  const pages = [...new Set(own.map((reading) => reading.page))];
  const on = (page: string) =>
    scored.filter((one) => one.reading.page === page);
  return {
    items: sum((one) => grades.items[one.reading.page].length),
    recalled: sum((one) => one.worth.recalled.length),
    lost: pages.reduce((total, page) => {
      const missed = grades.items[page].filter((_, item) =>
        on(page).filter((one) => !one.worth.recalled.includes(item)).length >= 2
      );
      return total + missed.length;
    }, 0),
    wrong: sum((one) => one.worth.wrong),
    wasted: sum((one) => one.worth.wasted),
    cards: sum((one) => one.reading.cards.length),
    usdPerReading: sum((one) => one.reading.usd) / own.length,
    recalledOn: Object.fromEntries(
      pages.map((page) => [
        page,
        on(page).reduce((total, one) => total + one.worth.recalled.length, 0),
      ]),
    ),
  };
}

/**
 * Whether [next] may take [served]'s place, by each condition of ADR 0363. [whole] names the pages
 * all of which is to be memorized: the word lists and the tables.
 */
export function verdict(
  served: Total,
  next: Total,
  whole: readonly string[],
): Readonly<Record<string, boolean>> {
  return {
    "at least 99% of the items the served prompt recalls":
      next.recalled >= 0.99 * served.recalled,
    "no more items missed twice or more": next.lost <= served.lost,
    "no more wrong cards": next.wrong <= served.wrong,
    "under a third of the cards not worth memorizing":
      next.wasted < served.wasted / 3,
    "word lists and tables as whole as before": whole.every((page) =>
      next.recalledOn[page] >= served.recalledOn[page]
    ),
    "at most 1.5 times the cost of a photo":
      next.usdPerReading <= 1.5 * served.usdPerReading,
  };
}

const rows = (text: string) =>
  text.split("\n").filter((line) => line.trim() !== "").map((line) =>
    line.split("\t")
  );

async function main(): Promise<void> {
  const [answers, folder, map] = Deno.args;
  if (map === undefined) {
    console.error(
      "usage: worth.ts <answers.json> <marks folder> <readings.json>",
    );
    Deno.exit(1);
  }
  const items: Record<string, string[]> = JSON.parse(
    await Deno.readTextFile(answers),
  );
  const readings: Reading[] = JSON.parse(await Deno.readTextFile(map));
  const marks: Record<string, Map<number, string>> = {};
  for (const page of Object.keys(items)) {
    marks[page] = new Map(
      rows(await Deno.readTextFile(`${folder}/${page}.txt`)).map((
        [card, mark],
      ) => [
        Number(card),
        mark ?? "",
      ]),
    );
  }
  const parts: Record<string, Map<number, string[]>> = {};
  const listed = await Deno.readTextFile(`${folder}/parts.txt`).catch(
    (error) => {
      if (error instanceof Deno.errors.NotFound) return "";
      throw error;
    },
  );
  for (const [page, item, letters] of rows(listed)) {
    (parts[page] ??= new Map()).set(
      Number(item),
      letters.split(",").map((one) => one.trim()),
    );
  }
  const grades = { items, marks, parts };
  for (const reading of readings) {
    const { recalled, wrong, wasted } = worthOf(reading, grades);
    const missed = items[reading.page].filter((_, item) =>
      !recalled.includes(item)
    );
    console.log(
      `${reading.page} ${reading.prompt} ${reading.round}: ${recalled.length}/${
        items[reading.page].length
      } recalled, ${wrong} wrong, ${wasted} wasted of ${reading.cards.length}; missed: ${
        missed.join("; ") || "none"
      }`,
    );
  }
  for (const prompt of new Set(readings.map((reading) => reading.prompt))) {
    console.log(prompt, totalOf(prompt, readings, grades));
  }
}

if (import.meta.main) await main();
