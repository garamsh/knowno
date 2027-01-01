# ADR 0374: Take a connected program's token at the MCP server alone

> Status: accepted
> Date: 2027-01-01

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- [ADR 0126](0126-connect-claude-and-chatgpt-through-one-remote-mcp-server-acting-as-the-signed-in-user.md) connects an AI app through the project's OAuth server, whose tokens carry a `client_id` claim, and has the `mcp` function accept those alone.
- The consent page says what a connected program may do: read, add, change and delete the user's notes and cards. The MCP tools are how it does that.
- The other Edge Functions and the web server serve the phone's and the web's own sign-in, whose tokens carry no `client_id`.

## Decision

- What a connected program may do is what the MCP tools do. Its token is taken by `mcp`, and by no other Edge Function and not as a session of the web.
- Each side decides it in one place, by the claim: `authenticate` in `supabase/functions/_shared/auth.ts` for the functions, and `createSessionClient` in `web/src/supabase/session-client.ts` for the web's pages, Server Actions, Route Handlers and proxy, the admin host's included.
- A claim of any value counts. A token without it is handled as before.

## Rejected

- **A check in each function and each page.** One added later would be without it until someone remembered.
- **Asking Auth whose token it is.** Auth answers `/auth/v1/user` for both kinds of token, and `mcp` needs that answer.

## Consequences

- A feature a connected program should have is added as an MCP tool.
- A function or a page that reads its caller another way is outside this decision, so a new one uses the same two.

## Signs the decision was wrong

- A connected program needs something the MCP server cannot offer as a tool.
- Auth issues a `client_id` claim to the app's or the web's own sign-in.
