# Cluster images

The images the aurora cluster runs and the workflow that pushes them to ECR. What each image holds is its own document's; the app's store releases are [`release.md`](release.md)'s.

## Current decisions

- `.github/workflows/cluster-images.yml` runs on a push to `main`, and pushes `knowno/web`, `knowno/functions` and `knowno/migrate` to `486152169996.dkr.ecr.ap-northeast-2.amazonaws.com`, for `linux/amd64`, built from the repository root ([ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md)).
- The Dockerfiles are `web/Dockerfile` ([`web.md`](web.md) §Image), `supabase/functions.Dockerfile` and `supabase/migrate.Dockerfile`.
- The tag is the commit's SHA, and no mutable tag is pushed. The cluster pins each image by the digest the run's summary names.
- An image is built when one of its inputs, listed in the workflow's filters, differs from the commit of the last successful run. A commit that changes the workflow builds all three.
- AWS access is the role `github-actions-knowno`, taken through GitHub's OIDC token. No AWS key is stored.
- The web build reads `https://api.knowno.app` and the repository variable `KNOWNO_SUPABASE_ANON_KEY`, a public anon key. A changed value reaches the image with the next commit that builds it.
- After a failure, re-run the failed jobs only, or push the fix: a repository refuses a tag it holds.
- Layers are cached in GitHub's Actions cache, one scope per image.

## Rationale

[ADR 0267](adr/0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md) records why the comparison is with the last successful run and not the previous push.

## Open questions

- Which version tags keep the digests the cluster runs from the repositories' 90-day expiry.
