// scripts/dump-counts.ts, and the statements supabase/restore/post-restore.sql copies from the
// migrations.
import assert from "node:assert/strict";
import { dumpCounts } from "./dump-counts.ts";

const ROOT = new URL("../", import.meta.url);

Deno.test("each tuple is one row, whatever its strings and nested calls hold", () => {
  const dump = [
    'INSERT INTO "public"."cards" ("id", "back") VALUES',
    "\t(1, 'a);\n\t(not a row'),",
    "\t(2, 'it''s ('),",
    "\t(3, pg_catalog.lower('X'));",
    'SELECT pg_catalog.setval(\'"public"."cards_id_seq"\', 3, true);',
    'INSERT INTO "private"."a" ("id") OVERRIDING SYSTEM VALUE VALUES',
    "\t(1);",
    'INSERT INTO "public"."cards" ("id", "back") VALUES',
    "\t(4, NULL);",
  ].join("\n");
  assert.deepEqual([...dumpCounts(dump)], [["public.cards", 4], [
    "private.a",
    1,
  ]]);
});

/** Each statement of sql opening a line with head, to the line that ends it. */
function statements(sql: string, head: RegExp): string[] {
  const found = sql.matchAll(new RegExp(`^${head.source}[^;]*;[ \\t]*$`, "gm"));
  return [...found].map((match) => match[0]);
}

Deno.test("post-restore.sql holds each storage policy, queue, cron job and auth trigger as the migrations define it", async () => {
  const migrations = new URL("supabase/migrations/", ROOT);
  const names = [...Deno.readDirSync(migrations)].map((entry) => entry.name)
    .sort();
  const applied = (await Promise.all(
    names.map((name) => Deno.readTextFile(new URL(name, migrations))),
  )).join("\n");
  const restore = await Deno.readTextFile(
    new URL("supabase/restore/post-restore.sql", ROOT),
  );
  for (
    const [head, count] of [
      [/create policy \w+ on storage\.objects/, 9],
      [/select pgmq\.create\(/, 1],
      [/select cron\.schedule\(/, 9],
      [/create trigger \w+ before delete on auth\.users/, 1],
    ] as const
  ) {
    const defined = statements(applied, head);
    assert.equal(defined.length, count, `${head} in the migrations`);
    assert.deepEqual(statements(restore, head), defined);
  }
});
