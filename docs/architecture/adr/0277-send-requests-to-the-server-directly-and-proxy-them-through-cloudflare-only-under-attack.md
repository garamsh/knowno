# ADR 0277: Send requests to the server directly, and proxy them through Cloudflare only under attack

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0269](0269-run-knowno-on-the-aurora-cluster-instead-of-hosted-supabase-and-vercel.md) had Cloudflare proxy every request and end its TLS.
- The privacy policy says where requests pass, so it has to hold both while Cloudflare proxies them and while it does not.

## Decision

- Requests for `knowno.app`, `www.knowno.app`, `admin.knowno.app` and `api.knowno.app` reach the server without passing Cloudflare's proxy. Their DNS stays on Cloudflare.
- While the service has to be protected from an attack, Cloudflare proxies those requests and ends their TLS, for that time only.
- Code holds in both states: the limits Cloudflare's proxy sets on a request or a response still bind what is written.
- This supersedes ADR 0269's "Cloudflare proxies requests and ends their TLS". The rest of ADR 0269 stands.

## Consequences

- The privacy policy names Cloudflare for DNS and for proxying under attack.
- `extract-cards` keeps [ADR 0268](0268-give-a-photo-back-when-its-answer-is-ready-more-than-100-s-after-its-request.md)'s 100 s, so while requests go direct a caller who receives a later answer is not charged for the photo.
- The assistant's stream keeps its keep-alive comment.
