// Moves main to a commit of dev the whole check set passed on, as a fast-forward
// (docs/architecture/ci.md, ADR 0338): make promote-main COMMIT=<commit>. It runs on the gh of the
// person promoting, not in a workflow: a ref a workflow's GITHUB_TOKEN moves starts no
// cluster-images run. gh fills {owner}/{repo} from the clone, and main's protection still applies.
import { FULL_CHECK, fullRunRefusal } from "./full-run.ts";
import { entry, fail, read } from "./process.ts";

const REPOSITORY = "{owner}/{repo}";

/** One value of a GitHub API answer. */
async function asked(path: string, jq: string): Promise<string> {
  return (await read("gh", ["api", `repos/${REPOSITORY}/${path}`, "--jq", jq]))
    .trim();
}

/** How `head` stands to `base`: ahead, behind, identical or diverged. */
const standing = (base: string, head: string) =>
  asked(`compare/${base}...${head}`, ".status");

async function main([commit, ...rest]: string[]): Promise<void> {
  if (!commit || rest.length > 0) fail("usage: promote-main <commit>", 2);
  const sha = await asked(`commits/${encodeURIComponent(commit)}`, ".sha");
  if (!["ahead", "identical"].includes(await standing(sha, "dev"))) {
    fail(`${sha} is not on dev; main is not moved`);
  }
  const fromMain = await standing("main", sha);
  if (fromMain === "identical") {
    console.log(`main is already at ${sha}`);
    return;
  }
  if (fromMain !== "ahead") {
    fail(`${sha} is not ahead of main (${fromMain}); main is not moved`);
  }
  const refusal = await fullRunRefusal(REPOSITORY, sha);
  if (refusal !== undefined) fail(`${refusal}; main is not moved`);
  // main's protection does not count the check of a run started by schedule or by hand, so it reads
  // the commit status ci-full.yml writes beside it.
  const status = await asked(
    `commits/${sha}/status?per_page=100`,
    `[.statuses[] | select(.context == "${FULL_CHECK}") | .state] | first // "none"`,
  );
  if (status !== "success") {
    fail(
      `the commit status ${FULL_CHECK} on ${sha} is ${status}, and main's protection asks for it: ` +
        "run the whole set on a commit of dev whose ci-full.yml writes it, as docs/architecture/ci.md shows; main is not moved",
    );
  }
  await read("gh", [
    "api",
    "--method",
    "PATCH",
    `repos/${REPOSITORY}/git/refs/heads/main`,
    "-f",
    `sha=${sha}`,
    "-F",
    "force=false",
  ]);
  console.log(`moved main to ${sha}`);
}

await entry(main);
