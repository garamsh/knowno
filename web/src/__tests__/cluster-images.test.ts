// @vitest-environment node
import { execFileSync } from "node:child_process";
import { existsSync, lstatSync, readFileSync, readlinkSync } from "node:fs";
import path from "node:path";

import dockerignore from "@balena/dockerignore";
import { DockerfileParser } from "dockerfile-ast";
import { Copy } from "dockerfile-ast/lib/instructions/copy";
import { PHASE_PRODUCTION_SERVER } from "next/constants";
import picomatch from "picomatch";
import { describe, expect, it } from "vitest";
import { parse } from "yaml";

import config from "../../next.config";

// Each filter of .github/workflows/cluster-images.yml against what its image's build reads
// (docs/architecture/cluster-images.md). It lives here for next.config.ts, which it imports.

const WORKFLOW = ".github/workflows/cluster-images.yml";
// The build step's `file:`, which dockerfileOf repeats; the test fails when the two part.
const FILE_EXPRESSION =
  "${{ matrix.image == 'web' && 'web/Dockerfile' || format('supabase/{0}.Dockerfile', matrix.image) }}";
const dockerfileOf = (image: string) =>
  image === "web" ? "web/Dockerfile" : `supabase/${image}.Dockerfile`;

const top = path.join(import.meta.dirname, "../../..");
const text = (file: string) => readFileSync(path.join(top, file), "utf8");

const files = execFileSync(
  "git",
  ["ls-files", "-z", "--cached", "--others", "--exclude-standard"],
  {
    cwd: top,
    encoding: "utf8",
  },
)
  .split("\0")
  .filter((file) => file !== "");

type Step = { uses?: string; with?: Record<string, unknown> };
type Workflow = { jobs: Record<string, { steps: Step[] }> };

function stepOf(workflow: Workflow, action: string): Record<string, unknown> {
  const step = Object.values(workflow.jobs)
    .flatMap((job) => job.steps)
    .find((candidate) => candidate.uses?.startsWith(`${action}@`));
  if (step?.with === undefined) throw new Error(`${WORKFLOW} has no ${action} step with inputs`);
  return step.with;
}

const workflow = parse(text(WORKFLOW)) as Workflow;
const filterStep = stepOf(workflow, "dorny/paths-filter");
const filters = parse(String(filterStep.filters)) as Record<string, unknown[]>;

/** A filter's patterns. A negation or a status rule matches differently, so neither is accepted. */
function patternsOf(image: string): string[] {
  return (filters[image] ?? []).map((pattern) => {
    if (typeof pattern !== "string" || pattern.startsWith("!")) {
      throw new Error(`${WORKFLOW}: the ${image} filter holds a rule this test cannot read`);
    }
    return pattern;
  });
}

/** The files no pattern matches, as dorny/paths-filter matches them: picomatch with `dot`. */
function uncovered(inputs: string[], patterns: string[]): string[] {
  const matches = picomatch(patterns, { dot: true });
  return inputs.filter((input) => !matches(input));
}

/** The sources a Dockerfile's COPY and ADD take from the build context. */
function contextSources(dockerfile: string): string[] {
  return DockerfileParser.parse(dockerfile)
    .getInstructions()
    .filter((instruction) => ["COPY", "ADD"].includes(instruction.getKeyword()))
    .flatMap((instruction) => {
      // --from names a stage or another image, not the context.
      // Not getFromFlag, which finds --from only where it is the one flag.
      const flags = instruction instanceof Copy ? instruction.getFlags() : [];
      if (flags.some((flag) => flag.getName() === "from")) return [];
      // The parser leaves each flag out of the arguments.
      const operands = instruction.getArguments().map((argument) => argument.getValue());
      const paths = operands[0]?.startsWith("[")
        ? (JSON.parse(operands.join(" ")) as string[])
        : operands;
      return paths.slice(0, -1).filter((source) => {
        if (source.includes("$") || source.startsWith("<<")) {
          throw new Error(`this test cannot tell what COPY or ADD reads from ${source}`);
        }
        return !URL.canParse(source);
      });
    });
}

/** The files a source selects: the path itself, all under it, or what its wildcards match. */
function selectedBy(source: string, from: string[]): string[] {
  const wanted = path.posix.join("/", source).slice(1).replace(/\/$/, "");
  if (wanted === "") return from;
  const glob = picomatch(wanted, { dot: true });
  return from.filter((file) => {
    const parts = file.split("/");
    return parts.some((_, i) => {
      const prefix = parts.slice(0, i + 1).join("/");
      return prefix === wanted || glob(prefix);
    });
  });
}

/** The repository's files an image's build reads, the files that define the build included. */
function inputsOf(image: string): string[] {
  const dockerfile = dockerfileOf(image);
  const specific = `${dockerfile}.dockerignore`;
  const ignoreFile = existsSync(path.join(top, specific)) ? specific : ".dockerignore";
  const defining = [WORKFLOW, dockerfile];
  let context = files;
  if (existsSync(path.join(top, ignoreFile))) {
    // BuildKit's matching is case-sensitive; the library's default is not.
    const ignore = dockerignore({ ignorecase: false }).add(text(ignoreFile));
    context = files.filter((file) => !ignore.ignores(file));
    defining.push(ignoreFile);
  }
  const copied = contextSources(text(dockerfile)).flatMap((source) => {
    const selected = selectedBy(source, context);
    if (selected.length === 0) {
      throw new Error(`${dockerfile} copies ${source}, which selects no file of its context`);
    }
    return selected;
  });
  return [...new Set([...defining, ...copied])].sort();
}

type Lockfile = { packages: Record<string, { link?: boolean; resolved?: string }> };

/** The directories of the packages a lockfile links rather than downloads: workspaces and `file:`. */
function linkedPackages(lockfile: Lockfile): string[] {
  return Object.values(lockfile.packages).flatMap((entry) =>
    entry.link === true && entry.resolved !== undefined ? [entry.resolved] : [],
  );
}

/** What web/'s build reaches by other means than its COPY lines, from the repository root. */
function webReaches(inputs: string[]): string[] {
  const links = inputs
    .filter((file) => lstatSync(path.join(top, file)).isSymbolicLink())
    .map((link) => path.join(path.dirname(link), readlinkSync(path.join(top, link))));
  const roots = Object.values(
    config(PHASE_PRODUCTION_SERVER).experimental?.turbopackAdditionalRoots ?? {},
  ).map((root) => path.relative(top, root.path));
  const packages = linkedPackages(JSON.parse(text("web/package-lock.json")) as Lockfile).map(
    (directory) => path.join("web", directory),
  );
  return [...new Set([...links, ...roots, ...packages])].sort();
}

describe("the cluster-images filters", () => {
  it("are read as the workflow builds: from the root, each image's Dockerfile, any one pattern", () => {
    expect(stepOf(workflow, "docker/build-push-action")).toMatchObject({
      context: ".",
      file: FILE_EXPRESSION,
    });
    expect(filterStep["predicate-quantifier"]).toBeUndefined();
    expect(Object.keys(filters).sort()).toEqual(["functions", "migrate", "web"]);
  });

  it.each(Object.keys(filters))("cover every file the %s image's build reads", (image) => {
    const inputs = inputsOf(image);
    const patterns = patternsOf(image);

    expect(
      uncovered(inputs, patterns),
      `${WORKFLOW}: the ${image} filter misses these inputs of ${dockerfileOf(image)}`,
    ).toEqual([]);

    // A warning, not a failure: it costs a rebuild, not a stale image, and a filter cannot leave
    // out what a .dockerignore does, as a negated pattern would match nearly every file.
    const read = new Set(inputs);
    const matches = picomatch(patterns, { dot: true });
    const unread = files.filter((file) => matches(file) && !read.has(file));
    if (unread.length > 0) {
      console.warn(
        `the ${image} filter also rebuilds on ${String(unread.length)} files its build does not read:\n${unread.join("\n")}`,
      );
    }
    console.log(
      `checked the ${String(inputs.length)} files the ${image} build reads (the COPY and ADD sources its .dockerignore admits, its Dockerfile and ignore file, the workflow) against its ${String(patterns.length)} patterns`,
    );
  });

  it("copy into the web image everything its links, Turbopack roots and linked packages reach", () => {
    const inputs = inputsOf("web");
    const reached = webReaches(inputs);
    expect(reached).not.toEqual([]);

    for (const target of reached) {
      const wanted = selectedBy(target, files);
      expect(wanted, `${target} holds no file of the repository`).not.toEqual([]);
      expect(
        wanted.filter((file) => !inputs.includes(file)),
        `the web build reaches ${target}, which web/Dockerfile or its ignore file leaves out`,
      ).toEqual([]);
    }
  });

  it("name the paths a filter with one pattern taken out no longer covers", () => {
    const inputs = inputsOf("web");
    const without = patternsOf("web").filter((pattern) => pattern !== "app/assets/fonts/**");

    const missed = uncovered(inputs, without);
    expect(missed).not.toEqual([]);
    expect(missed.every((file) => file.startsWith("app/assets/fonts/"))).toBe(true);
  });

  it("take as sources what COPY and ADD read from the context, not a stage or a URL", () => {
    expect(
      contextSources(
        [
          "FROM a AS one",
          "COPY --chown=u:g x y /to/",
          'COPY ["z w", "/to/"]',
          "ADD --checksum=sha256:0 https://example.com/c.tar.gz /c",
          "COPY --from=one /built /to",
          "ADD v /to",
        ].join("\n"),
      ),
    ).toEqual(["x", "y", "z w", "v"]);
  });

  // web/ links no package today, so a lockfile made here shows the reading.
  it("find a lockfile's linked packages", () => {
    expect(
      linkedPackages({
        packages: {
          "node_modules/shared": { link: true, resolved: "../shared" },
          "node_modules/next": { resolved: "https://registry.npmjs.org/next" },
        },
      }),
    ).toEqual(["../shared"]);
  });
});
