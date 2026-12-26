// scripts/push-image.ts against a stub of regctl that keeps the registry's tags in a file.
import assert from "node:assert/strict";
import { host, program, RECORD, repository } from "./testing.ts";

const BUILT = `sha256:${"a".repeat(64)}`;
const EARLIER = `sha256:${"b".repeat(64)}`;
const OTHER = `sha256:${"c".repeat(64)}`;
const SOURCE = `localhost:5000/knowno/web@${BUILT}`;
const IMAGE = "registry.test/knowno/web";
const VERSION = `${IMAGE}:0.1.7`;
const SHA = `${IMAGE}:0f0f`;

/**
 * Stubs regctl. `manifest head` answers from `tags`, one "<reference> <digest>" a line, with a 404
 * for a reference not listed, or fails as `lookup` words it; `image copy` adds its target there,
 * holding the digest of its source.
 */
function registry(lookup?: string) {
  return {
    regctl: `${RECORD}
tags="$(dirname "$0")/tags"
touch "$tags"
case "$1 $2" in
  "manifest head")
    ${lookup ? `echo '${lookup}' >&2; exit 1` : ""}
    found=$(sed -n "s|^$3 ||p" "$tags")
    [ -n "$found" ] || { echo "failed to request manifest head $3: request failed: not found [http 404]" >&2; exit 1; }
    echo "$found" ;;
  "image copy")
    echo "$4 \${3#*@}" >>"$tags"
    echo "$4" ;;
esac`,
  };
}

async function pushed(held: Record<string, string> = {}, lookup?: string) {
  const repo = await repository();
  const stubs = await host(registry(lookup));
  await Deno.writeTextFile(
    `${stubs.path}/tags`,
    Object.entries(held).map(([tag, digest]) => `${tag} ${digest}\n`).join(""),
  );
  const ran = await program(
    repo,
    "push-image",
    [SOURCE, IMAGE, "0.1.7", "0f0f"],
    { PATH: stubs.path },
  );
  const calls = (await stubs.log()).split("\n");
  return {
    ...ran,
    copies: calls.filter((call) => call.startsWith("regctl image copy")),
    calls,
  };
}

Deno.test("push-image copies the built image to the version tag, then tags it with the SHA", async () => {
  const ran = await pushed();

  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, `${BUILT}\n`);
  assert.deepEqual(ran.copies, [
    `regctl image copy ${SOURCE} ${VERSION}`,
    `regctl image copy ${IMAGE}@${BUILT} ${SHA}`,
  ]);
  assert.ok(
    ran.calls.includes(
      "regctl registry set registry.test --blob-max 52428800 --blob-chunk 52428800 --skip-check",
    ),
  );
});

Deno.test("push-image copies nothing when both tags name one image, and reports that one", async () => {
  const ran = await pushed({ [VERSION]: EARLIER, [SHA]: EARLIER });

  assert.equal(ran.code, 0, ran.stderr);
  assert.equal(ran.stdout, `${EARLIER}\n`);
  assert.deepEqual(ran.copies, []);
});

for (
  const [only, held, missing] of [
    ["version", VERSION, SHA],
    ["SHA", SHA, VERSION],
  ]
) {
  Deno.test(`push-image puts the missing tag on the image the ${only} tag alone names`, async () => {
    const ran = await pushed({ [held]: EARLIER });

    assert.equal(ran.code, 0, ran.stderr);
    assert.equal(ran.stdout, `${EARLIER}\n`);
    assert.deepEqual(ran.copies, [
      `regctl image copy ${IMAGE}@${EARLIER} ${missing}`,
    ]);
  });
}

Deno.test("push-image fails and copies nothing when the two tags name different images", async () => {
  const ran = await pushed({ [VERSION]: EARLIER, [SHA]: OTHER });

  assert.equal(ran.code, 1);
  assert.equal(ran.stdout, "");
  assert.match(ran.stderr, /name different images/);
  assert.deepEqual(ran.copies, []);
});

for (
  const [failure, answer] of [
    [
      "the credential is refused",
      "failed to request manifest head: unauthorized",
    ],
    ["the registry forbids it", "request failed: forbidden [http 403]"],
    [
      "the registry cannot be reached",
      "dial tcp: connect: connection refused",
    ],
  ]
) {
  Deno.test(`push-image does not take a tag for free when ${failure}`, async () => {
    const ran = await pushed({}, answer);

    assert.equal(ran.code, 1);
    assert.equal(ran.stdout, "");
    assert.match(ran.stderr, /could not tell whether/);
    assert.deepEqual(ran.copies, []);
  });
}
