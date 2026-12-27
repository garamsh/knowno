// Puts a cluster image's final number on the image its release candidate tag names, for
// .github/workflows/promote-cluster-images.yml (docs/architecture/cluster-images.md). Nothing is
// built: regctl tags the digest that `<version>-rc.1` names. `find` reads from GitHub which images
// the run of that number pushed, and holds no registry credential; `attach` tags them.
import { fullRunRefusal } from "./full-run.ts";
import { entry, fail, read } from "./process.ts";
import { digestOf, done } from "./registry.ts";

const VERSION = /^\d+\.\d+\.([1-9]\d*)$/;
const PUSH_JOB = /^push knowno\/(web|functions|migrate)$/;

/** The run number `version` ends in, which is its LOW. */
function runNumberOf(version: string): string {
  const number = version.match(VERSION)?.[1];
  if (number === undefined) {
    fail(`the version "${version}" is not <high>.<mid>.<run number>`, 2);
  }
  return number;
}

/** A GitHub API listing, every page, one line for each item `jq` prints. */
async function listed(path: string, jq: string): Promise<string[]> {
  const output = await read("gh", ["api", "--paginate", path, "--jq", jq]);
  return output.split("\n").filter((line) => line !== "");
}

/**
 * The images the cluster-images run of this number pushed; every one of its pushes succeeded, and the
 * whole check set passed on its commit.
 */
async function find(version: string): Promise<void> {
  const number = runNumberOf(version);
  const repository = Deno.env.get("GITHUB_REPOSITORY") ||
    fail("GITHUB_REPOSITORY is unset");
  const actions = `repos/${repository}/actions`;
  const [found] = await listed(
    `${actions}/workflows/cluster-images.yml/runs?branch=main&event=push&per_page=100`,
    `.workflow_runs[] | select(.run_number == ${number}) | "\\(.id)\\t\\(.head_sha)"`,
  );
  if (found === undefined) fail(`cluster-images has no run ${number} on main`);
  const [run, sha] = found.split("\t");
  const refusal = await fullRunRefusal(repository, sha);
  if (refusal !== undefined) fail(`${refusal}; nothing is tagged`);

  const jobs = await listed(
    `${actions}/runs/${run}/jobs?filter=latest&per_page=100`,
    '.jobs[] | "\\(.name)\\t\\(.conclusion)"',
  );
  const images = [];
  for (const job of jobs) {
    const [name, conclusion] = job.split("\t");
    const image = name.match(PUSH_JOB)?.[1];
    if (image === undefined) continue;
    if (conclusion !== "success") {
      fail(
        `run ${number} did not push knowno/${image} (${conclusion}); nothing is tagged`,
      );
    }
    images.push(image);
  }
  if (images.length === 0) fail(`run ${number} pushed no image`);
  console.log(JSON.stringify(images.sort()));
}

/**
 * Tags each image's candidate with the final number. Every image is looked up before any is tagged,
 * so a missing candidate or a taken number tags nothing. Prints "<tag> <digest>" for each.
 */
async function attach(
  version: string,
  registry: string,
  images: string[],
): Promise<void> {
  runNumberOf(version);
  const found = [];
  for (const image of images) {
    const repository = `${registry}/knowno/${image}`;
    const candidate = `${repository}:${version}-rc.1`;
    const digest = await digestOf(candidate);
    if (digest === undefined) {
      fail(`the registry holds no ${candidate}; nothing is tagged`);
    }
    const final = `${repository}:${version}`;
    const held = await digestOf(final);
    if (held !== undefined && held !== digest) {
      fail(
        `${final} already names ${held}, not the candidate's ${digest}; nothing is tagged`,
      );
    }
    found.push({ repository, final, digest, held });
  }

  for (const { repository, final, digest, held } of found) {
    if (held === undefined) {
      await done("image", "copy", `${repository}@${digest}`, final);
      const named = await digestOf(final);
      if (named !== digest) {
        fail(`${final} names ${named ?? "nothing"}, not ${digest}`);
      }
    } else console.error(`${final} already names ${digest}; left as it is`);
    console.log(`${final} ${digest}`);
  }
}

async function main(args: string[]): Promise<void> {
  const [command, version, registry, ...images] = args;
  if (command === "find" && version !== undefined && args.length === 2) {
    return await find(version);
  }
  if (command === "attach" && registry && images.length > 0) {
    return await attach(version, registry, images);
  }
  fail(
    "usage: promote-images find <version> | attach <version> <registry> <image>...",
    2,
  );
}

await entry(main);
