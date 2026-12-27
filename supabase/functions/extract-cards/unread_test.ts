import assert from "node:assert/strict";
import { MAX_UNREAD, parseUnread, UNREAD_CONTRACT } from "./unread.ts";

const place = (over: Record<string, unknown> = {}) => ({
  kind: "handwriting",
  row: "top",
  column: "right",
  left: 700,
  top: 100,
  right: 900,
  bottom: 200,
  ...over,
});

const boxOf = (over: Record<string, unknown>) =>
  parseUnread([place(over)])[0].box;

Deno.test("a place is answered as a line to show, its kind and its box widened on each side", () => {
  assert.deepEqual(parseUnread([place()]), [{
    line: "오른쪽 위 필기는 못 읽었어요",
    kind: "필기",
    box: { x: 0.62, y: 0.02, w: 0.36, h: 0.26 },
  }]);
});

Deno.test("each kind takes the particle its Korean name does", () => {
  const lines = ["handwriting", "print", "table", "formula", "picture"].map(
    (kind) => parseUnread([place({ kind })])[0].line,
  );
  assert.deepEqual(lines, [
    "오른쪽 위 필기는 못 읽었어요",
    "오른쪽 위 글씨는 못 읽었어요",
    "오른쪽 위 표는 못 읽었어요",
    "오른쪽 위 수식은 못 읽었어요",
    "오른쪽 위 그림은 못 읽었어요",
  ]);
});

Deno.test("a widened box stays inside the photo", () => {
  assert.deepEqual(boxOf({ left: 850, top: 0, right: 1000, bottom: 50 }), {
    x: 0.77,
    y: 0,
    w: 0.23,
    h: 0.13,
  });
});

Deno.test("a box that cannot be trusted is null, its line kept", () => {
  for (
    const over of [
      { left: 900, right: 700 },
      { right: 1200 },
      { left: "700" },
      // The middle of the box is at the bottom left, the place said to be at the top right.
      { left: 50, top: 800, right: 250, bottom: 900 },
      // Widened, it is most of the photo.
      {
        row: "middle",
        column: "center",
        left: 50,
        top: 50,
        right: 950,
        bottom: 950,
      },
    ]
  ) {
    const [one] = parseUnread([place(over)]);
    assert.equal(one.box, null, JSON.stringify(over));
    assert.match(one.line, /못 읽었어요$/);
  }
});

Deno.test("an entry that is no place is left out, and at most the first places are kept", () => {
  assert.deepEqual(parseUnread(undefined), []);
  assert.deepEqual(parseUnread([null, "x", place({ kind: "smudge" })]), []);
  assert.equal(
    parseUnread(Array.from({ length: MAX_UNREAD + 1 }, () => place())).length,
    MAX_UNREAD,
  );
});

Deno.test("the contract states every value a place may hold", () => {
  for (const [key, value] of Object.entries(place())) {
    assert.ok(UNREAD_CONTRACT.includes(`"${key}"`), key);
    if (typeof value === "string") {
      assert.ok(UNREAD_CONTRACT.includes(`"${value}"`), value);
    }
  }
});
