// The record of a run of the whole check set on a commit, which a release tag and a promoted image
// both need (docs/architecture/ci.md).
import { read } from "./process.ts";

/** The check ci.yml reports a run of the whole set under, on main and run by hand. */
const FULL_CHECK = "ci (full)";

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
  return `${FULL_CHECK} did not pass on ${sha}: ${result}. Where main's run skipped the commit, run the whole set on it as docs/architecture/ci.md shows`;
}
