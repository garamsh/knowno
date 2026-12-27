import assert from "node:assert/strict";
import { host, program, RECORD, repository } from "./testing.ts";

const SHA = "1".repeat(40);

/** A gh answering how the commit stands to dev and main, and what ci (full) concluded on it. */
function gh(
  {
    dev = "ahead",
    main = "ahead",
    conclusion = "success",
    status = "success",
  } = {},
): string {
  const runs = JSON.stringify({
    check_runs: [{
      status: "completed",
      conclusion,
      started_at: "2026-12-27T00:00:00Z",
    }],
  });
  return `${RECORD}
case "$*" in
  *"/commits/abc --jq"*) echo ${SHA} ;;
  *"/compare/${SHA}...dev "*) echo ${dev} ;;
  *"/compare/main...${SHA} "*) echo ${main} ;;
  *"/commits/${SHA}/status?"*) echo ${status} ;;
  *"/commits/${SHA}/check-runs?"*) echo '${runs}' ;;
  *"--method PATCH"*) echo '{}' ;;
  *) exit 1 ;;
esac`;
}

async function promoted(stub: string) {
  const repo = await repository();
  const { path, log } = await host({ gh: stub });
  const ran = await program(repo, "promote-main", ["abc"], { PATH: path });
  return { ran, calls: await log() };
}

const MOVE =
  `api --method PATCH repos/{owner}/{repo}/git/refs/heads/main -f sha=${SHA} -F force=false`;

Deno.test("promote-main fast-forwards main to a commit of dev the whole set passed on", async () => {
  const { ran, calls } = await promoted(gh());
  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, `moved main to ${SHA}\n`);
  assert.ok(calls.includes(MOVE), calls);
});

for (
  const [name, answers, refusal] of [
    ["a commit not on dev", { dev: "diverged" }, /is not on dev/],
    ["a commit behind main", { main: "behind" }, /is not ahead of main/],
    ["a commit beside main", { main: "diverged" }, /is not ahead of main/],
    [
      "a commit the whole set failed on",
      { conclusion: "failure" },
      /did not pass on/,
    ],
    [
      "a commit whose run was skipped",
      { conclusion: "skipped" },
      /did not pass on .*no run/,
    ],
    [
      "a commit without the status main's protection reads",
      { status: "none" },
      /commit status ci \(full\) on .* is none/,
    ],
  ] as const
) {
  Deno.test(`promote-main leaves main at ${name}`, async () => {
    const { ran, calls } = await promoted(gh(answers));
    assert.equal(ran.code, 1);
    assert.match(ran.stderr, refusal);
    assert.ok(!calls.includes("PATCH"), calls);
  });
}

Deno.test("promote-main moves nothing where main is already at the commit", async () => {
  const { ran, calls } = await promoted(gh({ main: "identical" }));
  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, `main is already at ${SHA}\n`);
  assert.ok(!calls.includes("PATCH"), calls);
});
