# ADR 0281: Draw the admin area dense and flat in Pretendard under a grouped side menu, one page per job

> Status: accepted
> Date: 2026-12-27

Append-only: once merged, the body below is not rewritten. A fact later found wrong is corrected in an appended note, not edited out; a revised decision is a new ADR that supersedes this one.

## Context

- The admin area was drawn with the service's tokens: Jua headings, 48 px controls, rounded cards on hard bottom edges and one column up to 1040 px wide ([ADR 0147](0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md), [ADR 0178](0178-serve-the-admin-area-at-admin-knowno-app-from-the-same-web-app-routed-by-host-in-its-own-shell-and-session.md)).
- One section held several jobs: 노트 held reports, held notes, the banned words and the triage; AI held the configurations and the provider keys; 관리자 held the audit log.
- The owner approved a mockup of a console read on a wide screen and asked for it, showing only what the existing data can fill.

## Decision

- The admin host draws its own look: Pretendard alone, 34 px controls, table rows of 40 px, radii of 6 to 8 px, bordered flat surfaces with no hard edge, and its own colours in both themes. The cobalt brand and the mascot lockup stay. The tokens are redrawn under `data-admin`, which only the admin routes render, so no token or component of the service changes its look.
- A side menu 232 px wide groups a page per job: 개요; 운영: 사용자, 신고, 공개 노트; AI: 사진 읽기, 말랑이; 설정: 요금제, 키와 비밀값, 관리자, 작업 기록.
- 개요 replaces 처리할 일: the week's figures, the photos read each day, what waits, the newest log entries and the reading's cost.
- A chosen user or plan opens in a column 440 to 460 px wide from 1536 px, and as a layer over the page below it.
- A cell of the mockup with no real data behind it is left out, and the others take its room: no stand-in value, empty frame or "준비 중".
- An address whose page moved redirects behind the gate.
- This supersedes ADR 0147's hard edges and Jua for the admin area alone, ADR 0178's side menu of 240 px and page of 1040 px, ADR 0181's user panel of 360 px and its place in the list's stead below 1024 px and its audit log on 관리자's page, ADR 0196's place for 말랑이 among seven sections, and ADR 0155's 처리할 일.

## Alternatives

- Changing the shared tokens and components: the service's pages and the app's shared design would change with them.
- A second set of admin components beside the shared ones: the buttons, sheets and confirmations would be written twice.
- Drawing the mockup's cells with no data as empty or as sample values: an operator would read them as measurements.

## Consequences

- A shared component drawn in the admin area takes the admin tokens; a change to one is checked on both hosts.
- The cells left out each need a read or a record that does not exist, and each is added with it.
