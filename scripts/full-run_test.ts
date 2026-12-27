import assert from "node:assert/strict";
import { latestResult } from "./full-run.ts";

const run = (hour: number, conclusion: string | null) => ({
  status: conclusion === null ? "in_progress" : "completed",
  conclusion,
  started_at: `2026-12-27T0${hour}:00:00Z`,
});

Deno.test("latestResult takes the run started last, whatever the order", () => {
  assert.equal(latestResult([run(1, "failure"), run(2, "success")]), "success");
  assert.equal(latestResult([run(2, "failure"), run(1, "success")]), "failure");
  assert.equal(latestResult([run(1, "success"), run(2, null)]), "in_progress");
});

Deno.test("latestResult passes over a skipped run, and names a commit with no other", () => {
  assert.equal(
    latestResult([run(2, "skipped"), run(1, "success")]),
    "success",
  );
  assert.equal(latestResult([run(1, "skipped")]), "no run");
  assert.equal(latestResult([]), "no run");
});
