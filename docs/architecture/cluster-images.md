# Cluster images

The images the aurora cluster runs and the workflow that pushes them to `registry.garam.sh`. What each image holds is its own document's; the app's store releases are [`release.md`](release.md)'s.

## Current decisions

- `.github/workflows/cluster-images.yml` runs on a push to `main`, and pushes `knowno/web`, `knowno/functions` and `knowno/migrate` to `registry.garam.sh`, for `linux/amd64`, built from the repository root ([ADR 0270](adr/0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md)).
- The Dockerfiles are `web/Dockerfile` ([`web.md`](web.md) §Image), `supabase/functions.Dockerfile` and `supabase/migrate.Dockerfile`.
- Each image is tagged `0.1.<run number>` and with the commit's SHA, and no mutable tag is pushed. The cluster pins the version tag and the digest, both named in the run's summary.
- In `0.1.<run number>` the run number is LOW ([`release.md`](release.md) §Version numbers of the app and the cluster images). Raising HIGH or MID means changing the `0.1.` the workflow tags with; the run number goes on, so LOW does not restart, and the changed workflow builds all three images.
- The version tag keeps the image: the registry deletes no version tag, and deletes an image under a SHA tag alone after 90 days.
- An image is built when one of its inputs, listed in the workflow's filters, differs from the commit of the last successful run. A commit that changes the workflow builds all three.
- `web/src/__tests__/cluster-images.test.ts`, in `make test`'s Vitest suite, reads each Dockerfile's `COPY` and `ADD` sources through its `.dockerignore`, and fails on a file the image's filter leaves out, naming it. For the web image it also fails where a link, a Turbopack root or a linked package reaches a file the build does not copy. A file a filter matches and no build reads is a warning, since it costs a rebuild and not a stale image. A `RUN --mount` that reads the context is not read.
- The registry and its credential are the variables `OCI_REGISTRY` and `OCI_REGISTRY_USERNAME` and the secret `OCI_REGISTRY_PASSWORD` of the GitHub environment `cluster-images`, which admits `main` alone. The push job alone names it, so a pull request gets none of them.
- The build pushes to a registry on the runner and holds no credential. The job logs in after it, and `scripts/push-image.ts` copies the image to `registry.garam.sh` with regctl, byte for byte, sending a blob over 50 MiB in 50 MiB requests: Cloudflare in front of the registry refuses one over 100 MB.
- A tag that holds an image is not pushed again. A re-run builds, then copies nothing where both tags name one image, and puts a missing tag on the image the other names. Two tags naming different images fail the job; push a new commit. A lookup answered with anything but the image or a 404 fails the job.
- The PM moves regctl's release with its checksum, and the stage registry's image digest, both written in the workflow; Dependabot moves neither.
- The web build reads `https://api.knowno.app` and the repository variable `KNOWNO_SUPABASE_ANON_KEY`, a public anon key. A changed value reaches the image with the next commit that builds it.
- The run number belongs to the workflow file: renaming the file restarts it at numbers already tagged, so a rename also has to keep new versions above those pushed.
- Layers are cached in GitHub's Actions cache, one scope per image.
- `scripts/push-image_test.ts`, run by `make test-db` through `scripts/deno.ts`, runs the copy against a stub of regctl.

## Rationale

[ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md) records why the comparison is with the last successful run and not the previous push, and why each image carries a version tag. [ADR 0270](adr/0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md) records the registry, the stage, the login after the build and what a re-run does.

## Open questions

None.
