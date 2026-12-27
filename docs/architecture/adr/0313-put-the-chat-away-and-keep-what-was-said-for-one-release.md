# ADR 0313: Put the chat away and keep what was said for one release

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

The app and the web offer a chat with 말랑이, opened from 홈's mascot and from the first run. The owner decided that the service is offered without it. A conversation is kept on the device alone, and may hold cards made and not yet added, so taking its screen away would take those cards with it. Deleting the chat's code and its function would make the decision hard to turn back.

## Decision

Neither client offers the chat: 홈's mascot is a drawing, the first note is made by hand, and the web's `/assistant` leads to 홈. For one release, 설정 opens "지난 대화" for a user whose device keeps a conversation: it shows what was said, adds the cards left and clears it, and sends no message. The chat's screens and the `assistant` function stay as they are, each client behind one switch.

This supersedes the ways into the chat that [ADR 0248](0248-meet-malangi-on-home-alone-offer-the-chat-once-a-day-in-a-bubble-over-the-mascot-and-open-it-naming-no-note.md) and [ADR 0249](0249-say-only-praise-in-home-s-chat-bubble-once-the-day-s-cards-are-done.md) set, while the chat is put away.

## Consequences

A user makes cards by hand, from a photo, from a file or through a connected AI. The switch and the code behind it are carried, tested, by both clients until the owner decides to bring the chat back or to delete it. An app of an earlier version still opens the chat, so the function goes on answering. "지난 대화" adds cards through the function's commit, which asks no model: messages can be refused, by taking the plans' configuration or key away, and the cards are still added, but not once the function itself is removed. "지난 대화" and what is left in it go with the release after.

## Signs the decision was wrong

First notes made fall after the release. Users ask where the chat went, or go on opening it in an earlier version. The code behind the switch has to be changed for reasons of its own while nobody can reach it.
