# ADR 0294: Publish the throwaway test stacks on ports below the range Linux gives outgoing connections

> Status: accepted; supersedes the port range of ADR-0014's "Port" decision
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0014](0014-database-tests-on-a-stack-of-their-own.md) publishes a run's database on the first port in 54400–54499 that the run reserves and that nothing listens on, and names as a sign it was wrong that something other than these runs holds those ports. The API, the web app and the mail catcher followed on 54500–54799.
- Linux takes the local port of an outgoing connection from `net.ipv4.ip_local_port_range`, 32768–60999 by default, which holds all of these.
- A port an outgoing connection has as its own has no listener, so the reservation finds it free, and Docker then fails to publish on it with "address already in use". Reproduced on 2026-12-27 with Docker 29.10.2: a connection made from port 54451, a probe of that port refused, and `docker run -p 54451:80` failed. The web app's server met the same (#158).

## Decision

- The throwaway stacks publish on 24400–24499 for the database, 24500–24599 for the API and 24700–24799 for the mail catcher, and the web app under test listens on 24600–24699. `PORTS` in `scripts/stack.ts` is the one place that names them.
- The rest of ADR 0014 stands: how a port is reserved, and how a stack is named and stopped.

## Consequences

- No outgoing connection takes one of these ports by itself. A program that binds one without listening on it still can.
- A checkout from before this change and one after it take ports from different ranges, so they do not meet.
- The ports of the shared local stack, in `supabase/config.toml`, are still within Linux's range. They are the Supabase CLI's defaults, `server-auth.md` names one of them, and a developer who starts that stack sees it fail.

## Signs the decision was wrong

- A run fails with "address already in use" on a port in 24400–24799.
- Another project's services on the same host take ports in 24400–24799.

## Alternatives rejected

- **Trying the next port when `supabase start` fails.** The start would be paid for again, and its failure told apart from every other by its message.
- **Testing a port by binding it.** It sees a port an outgoing connection holds, and an outgoing connection can still take the port between the test and Docker's publishing.
- **Reserving the old range in the kernel** (`net.ipv4.ip_local_reserved_ports`). Every host and runner would need the setting, as root.
