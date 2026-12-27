// scripts/promote-images.ts against stubs: a gh that answers for one run, and a regctl that keeps the
// registry's tags in a file.
import assert from "node:assert/strict";
import { host, program, RECORD, repository } from "./testing.ts";

const WEB = `sha256:${"a".repeat(64)}`;
const MIGRATE = `sha256:${"b".repeat(64)}`;
const OTHER = `sha256:${"c".repeat(64)}`;
const REGISTRY = "registry.test";
const image = (name: string) => `${REGISTRY}/knowno/${name}`;
const CANDIDATES = {
  [`${image("web")}:0.1.7-rc.1`]: WEB,
  [`${image("migrate")}:0.1.7-rc.1`]: MIGRATE,
};

/**
 * `run` is the id and commit the run listing prints, `jobs` the lines of that run's jobs, `full` what
 * ci (full) concluded on the commit.
 */
async function found(
  run: string,
  jobs: string[],
  version = "0.1.7",
  full = "success",
) {
  const checks = JSON.stringify({
    check_runs: [{
      status: "completed",
      conclusion: full,
      started_at: "2026-12-27T00:00:00Z",
    }],
  });
  const stubs = await host({
    gh: `${RECORD}
case "$*" in
  *workflows/cluster-images.yml/runs*) printf '%s' '${run}' ;;
  *commits/abc/check-runs?check_name=ci%20\\(full\\)*app_id=15368*) echo '${checks}' ;;
  *runs/99/jobs*) printf '%b' '${jobs.join("\\n")}' ;;
  *) exit 1 ;;
esac`,
  });
  const ran = await program(
    await repository(),
    "promote-images",
    ["find", version],
    { PATH: stubs.path, GITHUB_REPOSITORY: "o/r" },
  );
  return { ...ran, log: await stubs.log() };
}

/** The id and commit of the run, as the listing prints them. */
const RUN = "99\tabc";
const job = (name: string, conclusion = "success") => `${name}\\t${conclusion}`;

Deno.test("find names the images the run of the version's last number pushed", async () => {
  const ran = await found(RUN, [
    job("changes"),
    job("push knowno/web"),
    job("push knowno/migrate"),
  ]);

  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, `["migrate","web"]\n`);
  assert.match(ran.log, /select\(\.run_number == 7\)/);
});

for (
  const [what, run, jobs, message] of [
    ["there is no run of that number", "", [], /no run 7/],
    [
      "one of its pushes failed",
      RUN,
      [job("push knowno/web"), job("push knowno/migrate", "failure")],
      /did not push knowno\/migrate \(failure\)/,
    ],
    [
      "it built no image",
      RUN,
      [job("changes"), job("push knowno/${{ matrix.image }}", "skipped")],
      /pushed no image/,
    ],
  ] as const
) {
  Deno.test(`find fails where ${what}`, async () => {
    const ran = await found(run, [...jobs]);

    assert.equal(ran.code, 1);
    assert.equal(ran.stdout, "");
    assert.match(ran.stderr, message);
  });
}

Deno.test("find fails where the whole check set did not pass on the run's commit, and passes where it did", async () => {
  const pushed = [job("push knowno/web")];
  const refused = await found(RUN, pushed, "0.1.7", "failure");
  assert.equal(refused.code, 1);
  assert.equal(refused.stdout, "");
  assert.match(
    refused.stderr,
    /^ci \(full\) did not pass on abc: failure\..*; nothing is tagged\n$/,
  );

  const control = await found(RUN, pushed);
  assert.equal(control.code, 0, control.stderr);
  assert.equal(control.stdout, `["web"]\n`);
});

Deno.test("find refuses a version that is not three numbers", async () => {
  const ran = await found("99", [], "0.1.7-rc.1");

  assert.equal(ran.code, 2);
  assert.equal(ran.log, "");
});

async function attached(held: Record<string, string>, lookup?: string) {
  const stubs = await host({
    regctl: `${RECORD}
tags="$(dirname "$0")/tags"
case "$1 $2" in
  "manifest head")
    ${lookup ? `echo '${lookup}' >&2; exit 1` : ""}
    found=$(sed -n "s|^$3 ||p" "$tags")
    [ -n "$found" ] || { echo "request failed: not found [http 404]" >&2; exit 1; }
    echo "$found" ;;
  "image copy")
    echo "$4 \${3#*@}" >>"$tags" ;;
esac`,
  });
  await Deno.writeTextFile(
    `${stubs.path}/tags`,
    Object.entries(held).map(([tag, digest]) => `${tag} ${digest}\n`).join(""),
  );
  const ran = await program(
    await repository(),
    "promote-images",
    ["attach", "0.1.7", REGISTRY, "migrate", "web"],
    { PATH: stubs.path },
  );
  const copies = (await stubs.log()).split("\n")
    .filter((call) => call.startsWith("regctl image copy"));
  return { ...ran, copies };
}

const REPORT = `${image("migrate")}:0.1.7 ${MIGRATE}\n${
  image("web")
}:0.1.7 ${WEB}\n`;
const copy = (name: string, digest: string) =>
  `regctl image copy ${image(name)}@${digest} ${image(name)}:0.1.7`;

Deno.test("attach tags each candidate's digest with the final number", async () => {
  const ran = await attached(CANDIDATES);

  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, REPORT);
  assert.deepEqual(ran.copies, [copy("migrate", MIGRATE), copy("web", WEB)]);
});

Deno.test("attach run again tags only what is missing", async () => {
  const ran = await attached({
    ...CANDIDATES,
    [`${image("migrate")}:0.1.7`]: MIGRATE,
  });

  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, REPORT);
  assert.deepEqual(ran.copies, [copy("web", WEB)]);
});

for (
  const [what, held, message] of [
    [
      "an image has no candidate",
      { [`${image("migrate")}:0.1.7-rc.1`]: MIGRATE },
      /holds no .*web:0\.1\.7-rc\.1/,
    ],
    [
      "the final number names another image",
      { ...CANDIDATES, [`${image("web")}:0.1.7`]: OTHER },
      /already names/,
    ],
  ] as [string, Record<string, string>, RegExp][]
) {
  Deno.test(`attach tags nothing where ${what}`, async () => {
    const ran = await attached(held);

    assert.equal(ran.code, 1);
    assert.equal(ran.stdout, "");
    assert.match(ran.stderr, message);
    assert.deepEqual(ran.copies, []);
  });
}

Deno.test("attach does not take a failed lookup for a missing tag", async () => {
  const ran = await attached(CANDIDATES, "forbidden [http 403]");

  assert.equal(ran.code, 1);
  assert.match(ran.stderr, /could not tell whether/);
  assert.deepEqual(ran.copies, []);
});
