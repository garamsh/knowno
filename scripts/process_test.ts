// grantOf in process.ts, which hands a program run by another its grant, as run.sh does for make.
import assert from "node:assert/strict";
import { program, repository, write } from "./testing.ts";

/** Reads every program's grant, under the one test-migration-preview ships with. */
const PROBE = `import { entry, grantOf } from "./process.ts";
await entry(async () => {
  const lines = (await Deno.readTextFile("scripts/grants.txt")).split("\\n");
  const names = lines.filter((l) => /^[a-z-]+: /.test(l)).map((l) => l.split(":")[0]);
  for (const name of names) console.log(name, (await grantOf(name, "/a/tmp")).join(" "));
});
`;

async function grants(added = "") {
  const repo = await repository();
  await write(repo, "scripts/test-migration-preview.ts", PROBE);
  const file = `${repo}/scripts/grants.txt`;
  await Deno.writeTextFile(file, await Deno.readTextFile(file) + added);
  return await program(repo, "test-migration-preview", [], {
    KNOWNO_RESERVATIONS: "/a/reservations",
  });
}

Deno.test("grantOf fills every place in every program's grant", async () => {
  const { code, stdout, stderr } = await grants();
  assert.equal(code, 0, stderr);
  assert.match(
    stdout,
    /^migration-preview .*--allow-write=\/a\/tmp,\/a\/reservations /m,
  );
  assert.doesNotMatch(stdout, /[<>]/);
});

Deno.test("grantOf refuses a grant with a place it does not know", async () => {
  const { code, stderr } = await grants("probe: --allow-read=<elsewhere>\n");
  assert.equal(code, 1);
  assert.match(stderr, /the grant of probe has nothing for <elsewhere>/);
});
