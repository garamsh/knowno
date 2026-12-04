// Prints the rows a dump holds per table, as `schema.table=n,...`, the `counts` variable of
// supabase/restore/post-restore.sql. Reads `supabase db dump --data-only` output; prints table
// names and counts only. Usage: scripts/run.sh dump-counts <data.sql>
import { entry, fail } from "./process.ts";

/** Rows per table of the multi-row `INSERT INTO "schema"."table"` statements in dump. */
export function dumpCounts(dump: string): Map<string, number> {
  const counts = new Map<string, number>();
  const head =
    /^INSERT INTO "(\w+)"\."(\w+)" \(.*?\)(?: OVERRIDING \w+ VALUE)? VALUES/gm;
  // A string or a quoted name is one token, so what it holds opens and closes nothing.
  const token = /'(?:[^']|'')*'|"(?:[^"]|"")*"|[();]/g;
  for (let insert = head.exec(dump); insert; insert = head.exec(dump)) {
    let depth = 0;
    let rows = 0;
    token.lastIndex = head.lastIndex;
    for (let t = token.exec(dump); t; t = token.exec(dump)) {
      if (t[0] === "(" && depth++ === 0) rows++;
      else if (t[0] === ")") depth--;
      else if (t[0] === ";" && depth === 0) break;
    }
    const table = `${insert[1]}.${insert[2]}`;
    counts.set(table, (counts.get(table) ?? 0) + rows);
    head.lastIndex = token.lastIndex;
  }
  return counts;
}

if (import.meta.main) {
  await entry(async ([path]) => {
    if (!path) fail("usage: scripts/run.sh dump-counts <data.sql>", 2);
    const counts = dumpCounts(await Deno.readTextFile(path));
    if (counts.size === 0) fail(`${path} holds no INSERT INTO statement`);
    console.log([...counts].map(([table, n]) => `${table}=${n}`).join(","));
  });
}
