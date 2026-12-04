# Cluster images

The images the aurora cluster runs and the workflow that pushes them to ECR. What each image holds is its own document's; the app's store releases are [`release.md`](release.md)'s.

## Current decisions

- `.github/workflows/cluster-images.yml` runs on a push to `main`, and pushes `knowno/web`, `knowno/functions` and `knowno/migrate` to `486152169996.dkr.ecr.ap-northeast-2.amazonaws.com`, for `linux/amd64`, built from the repository root ([ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md)).
- The Dockerfiles are `web/Dockerfile` ([`web.md`](web.md) §Image), `supabase/functions.Dockerfile` and `supabase/migrate.Dockerfile`.
- Each image is tagged `0.1.<run number>` and with the commit's SHA, and no mutable tag is pushed. The cluster pins the version tag and the digest, both named in the run's summary.
- The version tag keeps the image: aurora's lifecycle policy never expires a `*.*.*` tag and expires other tags 90 days after push (garamsh/aurora ADR 0034).
- An image is built when one of its inputs, listed in the workflow's filters, differs from the commit of the last successful run. A commit that changes the workflow builds all three.
- `web/src/__tests__/cluster-images.test.ts`, in `make test`'s Vitest suite, reads each Dockerfile's `COPY` and `ADD` sources through its `.dockerignore`, and fails on a file the image's filter leaves out, naming it. For the web image it also fails where a link, a Turbopack root or a linked package reaches a file the build does not copy. A file a filter matches and no build reads is a warning, since it costs a rebuild and not a stale image. A `RUN --mount` that reads the context is not read.
- AWS access is the role `github-actions-knowno`, taken through GitHub's OIDC token. No AWS key is stored.
- The web build reads `https://api.knowno.app` and the repository variable `KNOWNO_SUPABASE_ANON_KEY`, a public anon key. A changed value reaches the image with the next commit that builds it.
- A repository refuses a tag it holds, so a job skips the build when both of its tags already name one digest, and a re-run passes over what it pushed. If only one tag was pushed, push a new commit.
- The run number belongs to the workflow file, so renaming the file restarts it and needs a new version prefix.
- Layers are cached in GitHub's Actions cache, one scope per image.

## Rationale

[ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md) records why the comparison is with the last successful run and not the previous push, and why each image carries a version tag.

## Open questions

None.
