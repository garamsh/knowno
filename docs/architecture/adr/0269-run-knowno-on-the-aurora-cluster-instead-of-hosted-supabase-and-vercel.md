# ADR 0269: Run knowno on the aurora cluster instead of hosted Supabase and Vercel

> Status: accepted; its Cloudflare proxying every request and ending its TLS superseded by ADR-0277
> Date: 2026-12-05

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- sauce cancelled the Supabase and Vercel subscriptions and decided that knowno's server, web and data move to the aurora cluster ([garamsh/discussions#6, comment of 2026-12-04](https://github.com/garamsh/discussions/discussions/6#discussioncomment-20139128); issue #1039). DNS was switched on 2026-12-04 at 17:29Z.
- Production deployed on merge: Supabase's GitHub integration applied migrations and Edge Functions, and Vercel built the web, in Tokyo beside the database.
- Alternatives considered: staying on the two hosted services was ended by that decision. How the images reach the cluster is [ADR 0267](0267-push-the-cluster-s-three-images-to-ecr-from-main-each-built-when-its-inputs-differ-from-the-last-successful-run.md)'s.

## Decision

- knowno runs on the aurora cluster, Kubernetes on Proxmox on garam's own hardware in South Korea. Cloudflare proxies requests and ends their TLS. Database backups and secrets are kept on AWS in Seoul (`ap-northeast-2`).
- Deploys go through cluster images (ADR 0267), which Argo CD deploys from garamsh/aurora: the web as a container, the functions behind the router of `supabase/router/`, and the migrations as a Job.
- `web/vercel.json` and its test are removed.
- Email (Resend), the AI providers and sign-in with Google and Apple are unchanged.
- This supersedes ADR 0180 whole; ADR 0030's region of the web's functions and `web/vercel.json`; and ADR 0111's deploy of migrations on merge through Supabase's GitHub integration. ADR 0111's preview and ADR 0019's portability rules stand.

## Consequences

- A merge alone changes nothing in production: the cluster runs what garamsh/aurora pins.
- A pull request gets no deployed preview of the web.
- The servers, their backups and their availability are garam's to run.
- The privacy policy names Cloudflare and AWS in place of Supabase and Vercel.

## Signs the decision was wrong

- Outages or data loss that come from running the servers ourselves.
- Production falls behind `main` unnoticed because nothing pins a new image.
