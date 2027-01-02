import assert from "node:assert/strict";
import {
  type Grades,
  type Reading,
  totalOf,
  verdict,
  worthOf,
} from "./worth.ts";

const grades: Grades = {
  items: { rules: ["one", "two", "three"], words: ["a", "b"] },
  marks: {
    rules: new Map([
      [1, "0"],
      [2, "1a"],
      [3, "1b"],
      [4, "W example"],
      [5, "B another rule's meaning"],
      [6, "0,xaside?"],
      [7, "2"],
    ]),
    words: new Map([[1, "0"], [2, "1"]]),
  },
  parts: { rules: new Map([[1, ["a", "b"]]]) },
};
const reading = (
  prompt: string,
  round: number,
  page: string,
  cards: number[],
  usd = 1,
): Reading => ({ prompt, round, page, cards, usd });

Deno.test("an item is recalled by a right card, one in parts only when every part is asked", () => {
  assert.deepEqual(worthOf(reading("p", 1, "rules", [1, 2]), grades).recalled, [
    0,
  ]);
  assert.deepEqual(
    worthOf(reading("p", 1, "rules", [1, 2, 3]), grades).recalled,
    [0, 1],
  );
});

Deno.test("a wrong card and a wasted one recall nothing and are counted apart", () => {
  assert.deepEqual(worthOf(reading("p", 1, "rules", [4, 5]), grades), {
    recalled: [],
    wrong: 1,
    wasted: 1,
  });
});

Deno.test("a card asking only what earlier cards asked is wasted, one adding a fact is not", () => {
  assert.equal(worthOf(reading("p", 1, "rules", [1, 1]), grades).wasted, 1);
  assert.equal(worthOf(reading("p", 1, "rules", [1, 6]), grades).wasted, 0);
  assert.equal(worthOf(reading("p", 1, "rules", [6, 1]), grades).wasted, 1);
});

Deno.test("a part asked after its whole item is wasted, a whole after one part is not", () => {
  const split = {
    ...grades,
    marks: { ...grades.marks, rules: new Map([[1, "1"], [2, "1a"]]) },
  };
  assert.equal(worthOf(reading("p", 1, "rules", [1, 2]), split).wasted, 1);
  assert.deepEqual(worthOf(reading("p", 1, "rules", [2, 1]), split), {
    recalled: [1],
    wrong: 0,
    wasted: 0,
  });
});

Deno.test("a card with no mark, or one naming no item, stops the count", () => {
  assert.throws(
    () => worthOf(reading("p", 1, "rules", [9]), grades),
    /card 9 has no mark/,
  );
  const unknown = {
    ...grades,
    marks: { ...grades.marks, words: new Map([[1, "2"]]) },
  };
  assert.throws(
    () => worthOf(reading("p", 1, "words", [1]), unknown),
    /unknown mark 2/,
  );
});

Deno.test("an item is lost when two or more readings of the prompt miss it", () => {
  const total = totalOf("p", [
    reading("p", 1, "rules", [1, 7]),
    reading("p", 2, "rules", [7]),
    reading("p", 3, "rules", [1, 2, 3]),
    reading("other", 1, "rules", []),
  ], grades);
  assert.equal(total.recalled, 5);
  assert.equal(total.lost, 1);
  assert.equal(total.items, 9);
});

Deno.test("each condition refuses on its own", () => {
  const served = {
    items: 200,
    recalled: 200,
    lost: 0,
    wrong: 1,
    wasted: 9,
    cards: 210,
    usdPerReading: 1,
    recalledOn: { words: 40, rules: 160 },
  };
  const next = {
    ...served,
    recalled: 198,
    wasted: 2,
    usdPerReading: 1.5,
    recalledOn: { words: 40, rules: 158 },
  };
  const failed = (change: Partial<typeof next>) =>
    Object.entries(verdict(served, { ...next, ...change }, ["words"]))
      .filter(([, held]) => !held).map(([name]) => name);
  assert.deepEqual(failed({}), [], "control: all hold at their limits");
  assert.match(failed({ recalled: 197 }).join(), /^at least 99%[^,]*$/);
  assert.match(failed({ lost: 1 }).join(), /^no more items missed twice[^,]*$/);
  assert.match(failed({ wrong: 2 }).join(), /^no more wrong cards$/);
  assert.match(failed({ wasted: 3 }).join(), /^under a third[^,]*$/);
  assert.match(
    failed({ recalledOn: { words: 39, rules: 159 } }).join(),
    /^word lists[^,]*$/,
  );
  assert.match(failed({ usdPerReading: 1.51 }).join(), /^at most 1.5[^,]*$/);
});
