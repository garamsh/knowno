// Copies an image from the stage, a registry on the runner, to the registry under two tags, for
// .github/workflows/cluster-images.yml (docs/architecture/cluster-images.md). regctl copies it byte
// for byte, so its digest is the one the build reported. The registry refuses another image under a
// tag it holds, and a re-run rebuilds what may not be the same bytes, so what a tag already names is
// kept: nothing is copied over it, and a missing second tag is put on the image the first names.
// Prints the digest both tags name, alone, on stdout.
import { entry, fail } from "./process.ts";
import { digestOf, done } from "./registry.ts";

// The proxy in front of the registry refuses a request over 100 MB, so a larger blob goes in parts.
const BLOB_BYTES = String(50 * 1024 * 1024);

async function main(args: string[]): Promise<void> {
  const [source, repository, ...tags] = args;
  const built = source?.match(/^([^/]+)\/.+@(sha256:[0-9a-f]{64})$/);
  if (!built || !repository?.includes("/") || tags.length !== 2) {
    fail(
      "usage: push-image <stage>/<name>@<digest> <registry>/<name> <tag> <tag>",
      2,
    );
  }
  const [, stage, digest] = built;
  await done("registry", "set", stage, "--tls", "disabled", "--skip-check");
  await done(
    ...["registry", "set", repository.split("/")[0]],
    ...["--blob-max", BLOB_BYTES, "--blob-chunk", BLOB_BYTES, "--skip-check"],
  );

  const references = tags.map((tag) => `${repository}:${tag}`);
  const held = [];
  for (const reference of references) held.push(await digestOf(reference));
  const kept = held.find((found) => found !== undefined);
  if (held.some((found) => found !== undefined && found !== kept)) {
    fail(
      `${references[0]} and ${references[1]} name different images, ${
        held[0]
      } and ${held[1]}; neither can be overwritten, so push a new commit`,
    );
  }

  // The image both tags are to name, and where it is copied from.
  const wanted = kept ?? digest;
  let from = kept ? `${repository}@${kept}` : source;
  for (const [i, reference] of references.entries()) {
    if (held[i] !== undefined) {
      console.error(`${reference} already names ${held[i]}; left as it is`);
      continue;
    }
    await done("image", "copy", from, reference);
    from = `${repository}@${wanted}`;
  }

  for (const reference of references) {
    const found = await digestOf(reference);
    if (found !== wanted) {
      fail(`${reference} names ${found ?? "nothing"}, not ${wanted}`);
    }
  }
  console.log(wanted);
}

if (import.meta.main) await entry(main);
