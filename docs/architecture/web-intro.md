# Web intro page

The page `knowno.app` shows a visitor with no session: what it says, how it is drawn, and how it is found. How the proxy chooses it over 홈 is [`web.md`](web.md) §Session and proxy's.

## Current decisions

### What it says

- It introduces the service in one page: the headline with "무료로 시작하기", two features each beside its picture (cards from a photo, the review days), what is free, and a last "무료로 시작하기". Both and "로그인" open `/login`.
- What is free is stated as two rows: 카드 만들기와 복습 "무료" and 사진으로 카드 만들기 "매달 무료로 써 보기". The photo row says a free use returns every month and names no count, so a change to 무료's monthly limit ([`server-plans.md`](server-plans.md)) leaves it true while the limit stays above none.
- It offers no paid plan and no trial.
- It ends with the `legal` feature's links and `SellerInfo`, as the sign-in page does ([`web-legal.md`](web-legal.md)).
- Its sentences are in 합쇼체, the one exception to [`design/copy.md`](design/copy.md) §Voice.
- It collects nothing: no analytics, and no font or script from another host.

### How it is drawn

- `web/src/app/intro/page.tsx` is a static Server Component, which `next build` prerenders, so its words are read without JavaScript. Its pictures are inline SVGs in `web/src/app/intro/_components/scenes.tsx`, coloured by the theme's tokens, each read as one image with a label.
- The hero and the last section are in `hero`, the features on `surface` and what is free on `ground`, in both themes. The headline, the headings and the sentences take the `intro-*` type sizes ([`design/theme.md`](design/theme.md) §Type), and "무료로 시작하기" is a button of this page alone: `intro-action` in navy on amber, `--intro-amber` in `web/src/styles/globals.css`, the same in both themes, with no edge under it.
- From 768 px each feature and its picture stand side by side, the picture's side alternating; below it they stack, the picture first.
- The hero's mascot and the last section's are the shared `Mascot`, which moves and holds still under reduced motion; the scenes' are still drawings ([`design/brand.md`](design/brand.md)).
- Its links load the page anew through `web/src/design/page-load-link.tsx` ([ADR 0383](adr/0383-open-the-intro-page-at-the-root-to-a-visitor-with-no-session-through-the-proxy.md)).

### How it is found

- Its title, description, canonical address `https://knowno.app/` and shared picture, `web/public/share.png`, are its metadata; the sitemap lists it ([`web.md`](web.md) §Search engines).

### Tests

Each line names a file and what it covers; the file holds the cases.

- `web/src/app/intro/__tests__/intro.test.tsx` — the headings, the links to sign-in, the two prices, the pictures' labels, the legal links and the seller's details, and the shared link's metadata.
- `web/e2e/intro.spec.ts` — against the built server: GET and HEAD of `/` without a cookie, as a browser and a crawler, listed and stored by no cache; `/intro` moved to `/`; the client router's requests sent to `/login`; the keyboard's way to sign-in and the way back from a legal page; no sideways scroll from 195 to 1920 px in both themes; the mascot still under reduced motion; the page without JavaScript; and against the local stack, a visitor and a signed-in user asking for `/` in both orders as a page, a move and a prefetch, the browser's back after sign-in, sign-out, and a session that has ended.

## Rationale

- [ADR 0383](adr/0383-open-the-intro-page-at-the-root-to-a-visitor-with-no-session-through-the-proxy.md) records why the page shares `/` with 홈, what keeps the two apart, and where its design departs from the screens'.

## Open questions

None.
