# ADR 0291: Stop checking the web for Vercel-only code

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0019](0019-web-app-stack-portability-and-sign-in.md) kept the web free of `@vercel/` packages and `runtime = 'edge'`, checked by `make lint`, so that an app deployed on Vercel first could move to a container.
- The web runs in a container on the aurora cluster ([ADR 0269](0269-run-knowno-on-the-aurora-cluster-instead-of-hosted-supabase-and-vercel.md)), and the Vercel project is deleted.
- With `cacheComponents` on, Next.js 16.5.3's build refuses a page that sets `runtime`: "Route segment config "runtime" is not compatible with `nextConfig.cacheComponents`".

## Decision

- `make lint` no longer looks for `@vercel/` packages or the edge runtime.
- The web still builds as `output: "standalone"` and runs on the Node.js runtime.

## Consequences

- Nothing refuses an `@vercel/` package by name.

## Signs the decision was wrong

- A dependency that works only on Vercel reaches the image.
- `cacheComponents` is turned off and an edge route that fails in the container is merged.

## Alternatives rejected

- **Keeping the check under another name.** The build already refuses the runtime setting, and there is no Vercel deployment for a package to tie the web to.
