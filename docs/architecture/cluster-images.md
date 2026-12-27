# Cluster images

The images the aurora cluster runs, the workflow that pushes them to `registry.garam.sh` as release candidates and the one that gives them their final number. What each image holds is its own document's; the app's store releases are [`release.md`](release.md)'s.

## Current decisions

- `.github/workflows/cluster-images.yml` runs on a push to `main`, and pushes `knowno/web`, `knowno/functions` and `knowno/migrate` to `registry.garam.sh`, for `linux/amd64`, built from the repository root ([ADR 0270](adr/0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md)).
- The Dockerfiles are `web/Dockerfile` ([`web.md`](web.md) §Image), `supabase/functions.Dockerfile` and `supabase/migrate.Dockerfile`.
- Each image is tagged `0.1.<run number>-rc.1` and with the commit's SHA, and no mutable tag is pushed. The run's summary names the candidate tag and the digest of each. The push gives no final number ([ADR 0275](adr/0275-push-a-cluster-image-as-rc-1-and-give-it-its-final-number-by-tagging-the-same-digest.md)).
- `gh workflow run promote-cluster-images.yml -f version=0.1.<run number>`, run on `main` once the candidates have been checked, tags the digest each `0.1.<run number>-rc.1` names with `0.1.<run number>`, building nothing. The cluster pins that tag and the digest, both named in the run's summary.
- The images promoted are those the `cluster-images` run of that number pushed, read from its jobs. An image an earlier run pushed keeps only its candidate until that run's number is promoted.
- The promotion tags nothing where the run is not on `main`, pushed no image or failed to push one, where the registry lacks a candidate, or where the final number already names another image. A lookup answered with anything but the image or a 404 fails it. Every image is looked up before any is tagged, and a second run tags only what is missing (`scripts/promote-images.ts`).
- In `0.1.<run number>` the run number is LOW ([`release.md`](release.md) §Version numbers of the app and the cluster images). Raising HIGH or MID means changing the `0.1.` the workflow tags with; the run number goes on, so LOW does not restart, and the changed workflow builds all three images. Images up to `0.1.19` were pushed under their final number.
- The registry keeps a final number's tag, and the image it names, for good. It deletes a candidate tag and a SHA tag 90 days after push; an image with a final number stays when its candidate tag is deleted.
- An image is built when one of its inputs, listed in the workflow's filters, differs from the commit of the last successful run. A commit that changes the workflow builds all three.
- `web/src/__tests__/cluster-images.test.ts`, in `make test`'s Vitest suite, reads each Dockerfile's `COPY` and `ADD` sources through its `.dockerignore`, and fails on a file the image's filter leaves out, naming it. For the web image it also fails where a link, a Turbopack root or a linked package reaches a file the build does not copy. A file a filter matches and no build reads is a warning, since it costs a rebuild and not a stale image. A `RUN --mount` that reads the context is not read.
- The registry and its credential are the variables `OCI_REGISTRY` and `OCI_REGISTRY_USERNAME` and the secret `OCI_REGISTRY_PASSWORD` of the GitHub environment `cluster-images`, which admits `main` alone. Only the job that pushes and the job that promotes name it, so a pull request gets none of them.
- The build pushes to a registry on the runner and holds no registry credential. The job logs in after it, and `scripts/push-image.ts` copies the image to `registry.garam.sh` with regctl, byte for byte, sending a blob over 50 MiB in 50 MiB requests: Cloudflare in front of the registry refuses one over 100 MB.
- A tag that holds an image is not pushed again. A re-run builds, then copies nothing where both tags name one image, and puts a missing tag on the image the other names. Two tags naming different images fail the job; push a new commit. A lookup answered with anything but the image or a 404 fails the job.
- The PM moves regctl's release with its checksum, written in both workflows, and the stage registry's image digest; Dependabot moves neither.
- The web build reads `https://api.knowno.app` and the repository variable `KNOWNO_SUPABASE_ANON_KEY`, a public anon key. A changed value reaches the image with the next commit that builds it.
- The run number belongs to the workflow file `cluster-images.yml`: renaming the file restarts it at numbers already tagged, so a rename also has to keep new versions above those pushed.
- The web image keeps its Server Actions' addresses between deploys, so a tab opened before a deploy goes on saving after it. Every deployed build takes one key, the secret `NEXT_SERVER_ACTIONS_ENCRYPTION_KEY` of the environment `cluster-images`, as a BuildKit secret, and the job fails before the build where it is unset or not 32 bytes in base64. A build that is not deployed needs none. An address also comes from its action's file path and exported name, so moving or renaming an action changes it ([ADR 0286](adr/0286-build-every-deployed-web-image-with-one-server-action-key-so-an-open-tab-goes-on-saving-after-a-deploy.md)).
- GitHub is the only place that holds that key. To replace it, put the output of `openssl rand -base64 32` in the secret, build a new web image and deploy it; only the tabs open at that deploy have to reload.
- The `functions` and `migrate` images' layers are cached in GitHub's Actions cache, one scope per image. The web image's are not, since its build takes a secret.
- `scripts/push-image_test.ts` and `scripts/promote-images_test.ts`, run by `make test-db` through `scripts/deno.ts`, run the copy and the promotion against stubs of regctl and `gh`.

## Rationale

[ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md) records why the comparison is with the last successful run and not the previous push, and why each image carries a version tag. [ADR 0270](adr/0270-push-the-cluster-s-three-images-to-registry-garam-sh-from-a-stage-on-the-runner.md) records the registry, the stage, the login after the build and what a re-run does. [ADR 0275](adr/0275-push-a-cluster-image-as-rc-1-and-give-it-its-final-number-by-tagging-the-same-digest.md) records the candidate and its promotion. [ADR 0286](adr/0286-build-every-deployed-web-image-with-one-server-action-key-so-an-open-tab-goes-on-saving-after-a-deploy.md) records the web image's one key.

## Open questions

None.
