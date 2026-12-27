// The record of a run of the whole check set on a commit, which a release tag, a promoted image and
// a move of main all need (docs/architecture/ci.md). Run as a program, `full-run <commit>` in
// GitHub Actions, it exits 0 where the set passed on the commit, which ci-full.yml skips by.
import { entry, fail, read } from "./process.ts";

/** The check ci-full.yml reports a run of the whole set under, run on dev and by hand. */
export const FULL_CHECK = "ci (full)";

/** The GitHub Actions app, so that no other app's check of that name counts. */
const GITHUB_ACTIONS_APP = 15368;

type CheckRun = {
  status: string;
  conclusion: string | null;
  started_at: string;
};

/** What the latest of the runs reported; one skipped, as on a pull request, reported nothing. */
export function latestResult(runs: CheckRun[]): string {
  const [latest] = runs
    .filter((run) => run.conclusion !== "skipped")
    .sort((a, b) => b.started_at.localeCompare(a.started_at));
  return latest === undefined ? "no run" : latest.conclusion ?? latest.status;
}

/** Why nothing may be released from the commit, or nothing where the whole set passed on it. */
export async function fullRunRefusal(
  repository: string,
  sha: string,
): Promise<string | undefined> {
  const { check_runs } = JSON.parse(
    await read("gh", [
      "api",
      `repos/${repository}/commits/${sha}/check-runs?check_name=${
        encodeURIComponent(FULL_CHECK)
      }&filter=all&per_page=100&app_id=${GITHUB_ACTIONS_APP}`,
    ]),
  ) as { check_runs: CheckRun[] };
  const result = latestResult(check_runs);
  if (result === "success") return undefined;
  return `${FULL_CHECK} did not pass on ${sha}: ${result}. Where no run reached the commit, run the whole set on it as docs/architecture/ci.md shows`;
}

async function main([sha]: string[]): Promise<void> {
  const repository = Deno.env.get("GITHUB_REPOSITORY");
  if (!sha || !repository) {
    fail("usage: full-run <commit>, with GITHUB_REPOSITORY set", 2);
  }
  const refusal = await fullRunRefusal(repository, sha);
  if (refusal !== undefined) fail(refusal);
  console.log(`ci (full) passed on ${sha}`);
}

if (import.meta.main) await entry(main);
