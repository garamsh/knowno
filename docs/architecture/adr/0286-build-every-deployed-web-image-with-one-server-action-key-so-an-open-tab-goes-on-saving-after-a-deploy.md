# ADR 0286: Build every deployed web image with one Server Action key, so an open tab goes on saving after a deploy

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- With Next.js 16.5.3 a Server Action's address is a hash of its file path, its exported name and a key. A build that is given no key makes its own, so each image has other addresses, and a tab opened before a deploy cannot save until it is reloaded.
- `NEXT_SERVER_ACTIONS_ENCRYPTION_KEY` gives a build its key.
- [ADR 0270](0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md) builds the images holding no credential, and from GitHub's Actions cache.

## Decision

- Every web image that is deployed is built with one key, a secret of the GitHub environment `cluster-images`, handed to the build as a BuildKit secret. The workflow fails before the build without it.
- A build that is not deployed, as on a pull request or a machine, needs no key.
- The web image's layers are not cached, since its build takes a secret. This replaces ADR 0270's build that holds no credential and its cache, for the web image alone; the registry's credential still comes after the build.

## Consequences

- An action called by open tabs keeps its file path and exported name, and goes on taking the argument the tabs before it send.
- Replacing the key cuts off the tabs open at that deploy once.
- The web image takes a whole build each time.

## Signs the decision was wrong

- Saves from tabs opened before a deploy fail after it, though no action moved.
- The web image's build time holds up its deploys.

## Alternatives rejected

- **A key kept in the repository or passed as a build argument.** Either is readable outside the build.
- **Reloading open tabs at a deploy.** A study session in progress is lost.
