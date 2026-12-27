# ADR 0307: Reserve the test stacks' ports in one directory, whatever TMPDIR is

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0014](0014-database-tests-on-a-stack-of-their-own.md) reserves a throwaway stack's port by creating a directory under `${TMPDIR:-/tmp}`, and names the stack's project from the port.
- A job on one host may be given a `TMPDIR` of its own. Two such jobs do not see each other's reservations, so both can take one port and with it one project id, and the `supabase stop --no-backup` of one stops the other's stack.

## Decision

- **Directory.** `scripts/run.sh` names the reservation directory: `/tmp/knowno-test-db`, or what `KNOWNO_RESERVATIONS` already names. `TMPDIR` does not move it.
- **Tests.** The tests of the programs that run a stack name a directory of their own through `KNOWNO_RESERVATIONS`, so they neither take nor see a real run's ports.

## Consequences

- Runs on one host reserve from one set of ports, whatever their environments, unless one is told to reserve elsewhere.
- `/tmp/knowno-test-db` stays behind, empty, after a run.
- Rejected: a project id of its own for each run. Two runs could still publish one port, and the second would fail to start.
