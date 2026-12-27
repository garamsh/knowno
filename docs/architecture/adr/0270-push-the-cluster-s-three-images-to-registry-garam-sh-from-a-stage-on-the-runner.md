# ADR 0270: Push the cluster's three images to registry.garam.sh from a stage on the runner

> Status: accepted; its version tag superseded by ADR-0275; its build without a credential and its cache superseded for the web image by ADR-0286
> Date: 2026-12-26

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The cluster's images move from ECR to `registry.garam.sh`, a registry garam runs. It takes a user name and a password, which the GitHub environment `cluster-images` holds for `main` alone. It refuses another image under a tag it holds (403), and the account deletes nothing. It keeps a version tag for good and deletes an image under a SHA tag alone after 90 days.
- Cloudflare in front of it refuses a request over 100 MB, and `knowno/functions` has a layer of 243 MB, so a push straight from `docker/build-push-action` gets 413.
- garamsh/garam-server's release pushes to a registry on the runner and copies on with regctl, which sends a large blob in parts.
- Alternatives considered:
  - `docker/build-push-action` or `docker push` to the registry. Each sends a layer in one request.
  - `load: true` into the runner's image store, then `docker push` to the stage, as garamsh/garam-server does for its attested images. It needs the containerd image store, a daemon restart. These images carry no attestations, so the builder pushes to the stage itself.
  - `regclient/actions/regctl-installer`. It verifies no checksum where cosign is absent, and runs what it downloaded.
  - A login before the build, to skip building what is already pushed. The runner would hold the password while the repository's code and its dependencies build.
  - Passing over a re-run only when both tags name one image, as ADR 0267 has it. A push stopped between the two tags could then not be finished, since a rebuild need not give the same bytes and the registry refuses them under the taken tag.

## Decision

The three images are pushed to `registry.garam.sh` alone, under the names and tags of ADR 0267. The build pushes to a registry on the runner and holds no credential; the job logs in after it, and `scripts/push-image.ts` copies the image on by digest with regctl, sending a blob over 50 MiB in 50 MiB requests. Where a tag already names an image, nothing is copied over it and the missing tag is put on that image; two tags naming different images fail the job. Only a 404 counts as a free tag. The push job alone names the environment `cluster-images`. No AWS role or OIDC token is used.

This supersedes ADR 0267's registry, its push role and its handling of a re-run. When an image is built, how it is tagged and how runs are ordered stand.

## Consequences

- A re-run builds every image the run builds again, from the cache, then copies only what is missing.
- A re-run after one tag was pushed finishes the push with the image already there, not the one it just built.
- The registry's password is a long-lived secret, where ADR 0267's role was taken through OIDC.
- The PM moves regctl's release with its checksum, and the stage's image digest; Dependabot moves neither.
- The cluster has to pull from `registry.garam.sh`, which garamsh/aurora configures.

## Signs the decision was wrong

- A push fails at Cloudflare's limit.
- The digest in a run's summary is not what the cluster can pull under the tag.
- The cluster cannot pull a running digest because the registry deleted it.
