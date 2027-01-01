# Design theme

The shared light and dark theme of the phone and the web: where it lives, its colour tokens, its type, spacing, radius, height and edge scales, its fonts, Google's button, and the user's choice of theme.

## Current decisions

### Where it lives

- `app/lib/design/theme.dart` holds every token as `AppColors` (a light and a dark set), `AppType`, `AppSpace`, `AppRadius`, `AppSize` and `AppShadow`, `AppStatusBar`, the status bar's clear style with glyphs that read on a light or a dark ground ([ADR 0193](../adr/0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md)), and the light and dark `ThemeData` built from them ([ADR 0011](../adr/0011-shared-app-theme-bundled-font-and-today-builder.md), [ADR 0021](../adr/0021-type-and-spacing-scales-and-a-shared-component-layer.md)). `app/lib/design/theme_choice.dart` holds the user's choice.
- `web/src/styles/globals.css` declares the same tokens under the same names in kebab case ([`web.md`](../web.md)); `web/src/design/theme.ts` and `theme-choice.tsx` hold the web's choice and its store.
- No file under `app/lib/` writes a colour but the theme, Google's button and the mascot's generated drawing, and none writes a spacing or font-size number but the theme, the components in `app/lib/design/`, Google's button and `CardText`, which scales the `AppType` style it is given; `app/test/design/theme_test.dart` enforces both.
- The web's admin area redraws these colours, type sizes, radii and spacing for itself in `web/src/styles/admin.css` ([ADR 0281](../adr/0281-draw-the-admin-area-dense-and-flat-in-pretendard-under-a-grouped-side-menu-one-page-per-job.md)); the values here are the service's and the app's.

### Colour

The colours are cobalt ([ADR 0147](../adr/0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md)), with coral the mascot's alone.

| Token | Light | Dark | Use |
|---|---|---|---|
| `ground` | `#EEF3FF` | `#111A2E` | the screen's ground |
| `surface` | `#FFFFFF` | `#232F4E` | a card, a group, a row |
| `raised` | `#FFFFFF` | `#2E3B60` | a menu, a neutral chip |
| `bar` | `#FFFFFF` | `#2C3A60` | the tab bar |
| `scrim` | black at 40%, `#00000066` | black at 60%, `#00000099` | what a sheet or a dialog dims the screen behind it with; never a brand tint |
| `edge` | `#C9D6FB` | `#0A1020` | a solid object's hard edge; decoration, carries nothing |
| `ink` | `#13224A` | `#EEF2FF` | text; the fill of a small mark, under `onInk` |
| `ink2`, `muted` | `#44527A` | `#B3BEDC` | quieter text |
| `hairline`, `brandTint` | `#DCE5FD` | `#34405F` | `brandTint`: a tonal fill, a blank, a selected chip |
| `outline` | `#C9D6FB` | `#34405F` | a table's lines, a field's border, the empty previous card's dashed place |
| `line`, `lineOnTint` | `#C9D6FB`, `#A9BCF3` | `#4A587D`, `#6377A6` | the light line between a made card's front and its answer, and between a bar's actions: `line` on the surface, `lineOnTint` on `brandTint`; decoration, the two sides being two texts |
| `know` | `#14683F` | `#8CE6BC` | "Know" |
| `dontKnowText` | `#A3202F` | `#FFA8BA` | "Don't know", red text |
| `knowLine` | `#1D8A54` | `#55B784` | the line and the mark of the card answered "Know" just before, 3:1 on the surface and the ground, never text ([ADR 0339](../adr/0339-draw-the-answered-card-flat-with-a-mark-of-its-grade-show-the-next-card-s-edge-and-align-a-card-s-text-by-its-lines.md)) |
| `dontKnowLine` | `#D4483A` | `#FF9C8C` | the same of a card answered "Don't know" |
| `primary` | `#2547D0` on `#172E94` | `#8AB4FF` on `#4A78D6` | the one fill, under `onPrimary`, white light and `#0D1424` dark |
| `accent` | `#2547D0` | `#8AB4FF` | every coloured word and mark; 7.26:1 on the surface light and 6.33:1 dark |
| `hero` | `#2547D0` | `#1A2F78` | a full-screen colour surface, under white `onHero` |
| `todayMark` | `#FB7262` | `#FB7262` | how far today is filled on 홈, the mascot's coral, within `todayRing` ([ADR 0340](../adr/0340-draw-each-of-home-s-days-as-far-as-its-goal-was-met.md)) |
| `todayRing` | `#CF4434` | `#FF9C8C` | today's ring on 홈 until it is met, 4.17:1 on the ground light and 8.58:1 dark |
| `todayText` | `#8A2114` | `#FFB3A6` | today's "오늘" on 홈 until it is met, 8.19:1 on the ground light and 10.12:1 dark |
| `dayFull` | `#2547D0` | `#8AB4FF` | a day met on 홈, under its check in `dayCheck`, `#FFFFFF` light and `#10204A` dark; 6.54:1 on the ground light and 8.30:1 dark |
| `dayEmpty` | `#F4FAF3` | `#101C2E` | a day not met on 홈, and `dayPart`, `#8FA9F2` light and `#4C6BBE` dark, how far it is filled |
| `dayRing` | `#4A69DC` | `#7D9FEE` | the ring of a day not met on 홈, 4.35:1 on the ground light and 6.66:1 dark |
| `dayText` | `#26325C` | `#D5DEF5` | the weekdays on 홈, 11.16:1 on the ground light and 12.88:1 dark |
| `streakNumber` | `#2140C0` | `#9CC0FF` | the count in "n일 연속" on 홈, 7.39:1 on the ground light and 9.41:1 dark |
| `heroButton` | white | white | a button or chip on the hero, under `onHeroButton` (`#2547D0`), on `onHeroEdge` (`#C9D6FB`), alike in both themes ([ADR 0327](../adr/0327-fill-home-s-sky-with-a-scene-whose-parts-each-keep-their-own-place.md)) |
| `plain` | `#FFFFFF` | `#121315` | the Plus page's ground, the one screen with no blue ground, under `onPlain` (`#17181A`, `#F2F3F4`; 17.77:1 light and 16.73:1 dark) and `plainMuted` (`#63666C`, `#A4A8AF`; 5.76:1 and 7.79:1), its boxes in `plainLine` (`#E3E4E6`, `#303338`); `plainTheme` puts them in the places of the ground, the surfaces, the text and the lines ([ADR 0361](../adr/0361-sell-plus-on-a-page-of-its-own-with-no-colour-but-the-blue-of-what-is-chosen-and-pressed.md)) |
| `settingsGround`, `settingsGroup` | `#F4F4F5`, `#FFFFFF` | `#121315`, `#1D1F22` | 설정's ground and groups, with no blue tint, under `onPlain` and `plainMuted` ([ADR 0369](../adr/0369-draw-settings-as-a-phone-s-own-settings-with-a-few-rows-that-open-the-rest.md)) |
| `settingsChevron` | `#B4B7BC` | `#6C7077` | a settings row's chevron; decoration, the row's words say what it opens |

- Every modal's barrier is `scrim` alone: the phone's `bottomSheetTheme.modalBarrierColor`, the web's `backdrop:bg-scrim` on `Sheet` and `AuthoringScreen`. `theme_test.dart` and the web's `class-rules.ts` refuse any other barrier or `backdrop:` colour (issue #717).
- `accent` is the current tab's label, a count, a progress bar's fill, a chart's today bar, a selected ring, a quiet button's label on a coloured ground and the on switch.
- A notice, a snack bar, is `ink` on `notice` (white, dark `#34405F`) inside a 1 px `noticeLine` (`#C9D6FB`, `#5A6A95`) and a soft shadow; its action is a tonal button, `onNoticeButton` (`#2547D0`, `#DCE8FF`) on `noticeButton` (`#DCE5FD`, `#4B5A85`), and goes under the words across the bar where both do not fit on a line.
- 분석's bars draw the mastered cards in `accent`, the learning in `progressLearning` (`#A9BDF7`, dark `#5571B8`) and the new in `progressNew` (`#DCE5FD`, dark `#46557F`), the last two under 3:1 on the surface, the counts told in words ([ADR 0318](../adr/0318-draw-the-analysis-screen-s-bars-in-three-shades-with-the-learning-and-new-parts-light.md)).
- `primary` is the one fill; [`principles.md`](principles.md) §One primary action per screen says how many.
- Green and red mean "안다" and "모른다" alone: answers and grades. No grade has a fill of its own: a previous card's grade is a 2.5 px line on the surface and a mark at its corner, `knowLine` or `dontKnowLine` ([ADR 0339](../adr/0339-draw-the-answered-card-flat-with-a-mark-of-its-grade-show-the-next-card-s-edge-and-align-a-card-s-text-by-its-lines.md)). Words on the green and red tints, the coach's demonstration's, are `onKnowTint` (`#14683F` light, `#8CE6BC` dark) and `onDontKnowTint` (`#A3202F` light, `#FFA8BA` dark). No screen draws a streak flame, so no token holds one.
- The mark on what study hides ([ADR 0370](../adr/0370-set-each-card-of-a-note-s-list-in-its-own-box-front-beside-answer-and-mark-what-study-hides-with-a-plain-fill.md)): a note's card list, study's cards and the card editor's preview mark a hidden place inside shown text, and nothing else, with a plain fill: `hidden`, light `#DFE8FF` and dark `#3A4C7E`, behind an answer shown, and `hiddenBox`, light `#C1D0FA` and dark `#4E66A3`, in an empty place. The web's tokens are `--color-hidden` and `--color-hidden-box`. Text on either is `ink`, 4.5:1 in both themes.
- 홈's sky is `hero` with its words in `onHero`, up behind the status bar, whose glyphs are light over it, and on the web below 1024 px the browser bar's `theme-color` in the theme the page is drawn in; the profile button is in `heroButton`; on the ground the streak's count in `streakNumber` over the days' own colours ([ADR 0340](../adr/0340-draw-each-of-home-s-days-as-far-as-its-goal-was-met.md)), and the one action in `primary` or, once the day is done, the secondary's `surface` ([ADR 0193](../adr/0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md)). A learning share of a progress bar is `chartQuiet`, and a progress bar's counts are always in text beside it ([ADR 0036](../adr/0036-organise-the-app-in-today-decks-and-record-tabs-and-define-the-daily-goal-forecast-and-card-progress.md)).
- `deckPeach`, `#FFE3DC` light and `#4A3330` dark, is the ground behind 말랑이's face beside the chat, and the last of the six colours a deck's tile took before the covers ([ADR 0330](../adr/0330-list-the-notes-by-their-covers-and-two-lines-of-words-and-put-the-menu-s-icons-over-its-names.md)). A cover holds its own colours.
- The 분석 screen's panels ([`study.md`](../study.md), [ADR 0319](../adr/0319-show-an-analysis-of-the-answers-in-place-of-the-record-computed-alike-on-both-clients.md)):
  - a stuck note's first bar and the mastered part are `accent`, the other bars and the learning part `progressLearning`, the new part `progressNew`, a bar's track `hairline`;
  - the heatmap's steps `heat0` to `heat3`, light `#E9EEFB`, `#C3D1FB`, `#7F9BEF`, `#2547D0`, dark `#2C3859`, `#3E5490`, `#5F82CF`, `#8AB4FF`; every two adjacent steps differ in lightness by at least 1.3:1. A studied day's step is the third of 1 to the busiest day shown its cards fall in;
  - a panel's figures are read with their words, and each studied day with its cards. The web's `/record` draws the same tokens by the same rules ([`web-study.md`](../web-study.md)).
- Every text pair the screens draw meets WCAG AA (4.5:1), each grade's chip 3:1 on the ground, in both themes.

### Type

`AppType`, Jua for what we write and Pretendard for what a user wrote, and the theme's `TextTheme` built from it ([ADR 0027](../adr/0027-draw-both-clients-in-the-smartman-brand-and-the-v2-screens.md)). Below the titles the roles take two sizes, the body's 16 and the caption's 13, but in the making of cards from photos, whose lines and bars take `note`'s 15 ([ADR 0119](../adr/0119-draw-every-screen-from-one-radius-scale-one-chip-three-type-sizes-a-press-dim-and-three-haptics-and-a-hidden-blank-as-an-empty-underlined-gap.md)); the web's classes are `text-` and the role in kebab case.

| Role | Size / line / weight | Use |
|---|---|---|
| display | 28 / 36, Jua | Material's display styles |
| title | 26 / 34, Jua | a pushed screen's and a sheet's title, the photo import list's title, the first-run heading, 홈's hero title but today's count |
| deckTitle | 28 / 36, Jua | the 노트 and 분석 tabs' titles |
| deckName | 28 / 36 / 800, −0.8 | a title a user wrote: the deck name on its screen, a sheet's title holding a name |
| figure | 38 / 46, Jua, tabular digits | a large count |
| heroFigure | 58 / 68, Jua | today's count on 홈's hero ([ADR 0150](../adr/0150-open-on-a-home-of-today-on-the-hero-with-the-notes-in-a-drawer-keep-the-menu-on-a-note-and-make-a-note-on-a-full-screen.md)) |
| heroTitle | 40 / 50, Jua | The title of the card a session stops on ([ADR 0366](../adr/0366-set-each-day-s-goal-from-the-user-s-own-amount-and-study-on-past-it-with-no-daily-minutes.md)) |
| heroWords | 44 / 68, Jua | "다 했어요" in the count's place on the web's 홈 hero, clear of the cloud beside it ([ADR 0327](../adr/0327-fill-home-s-sky-with-a-scene-whose-parts-each-keep-their-own-place.md)) |
| headline | 20 / 28, Jua | a section's title, a figure's unit |
| body | 16 / 24 / 500 | running text, field text |
| bodyStrong | 16 / 24 / 700 | a row's title, a photo group's header, the record tab's target, a card row's front |
| label | 16 / 24, Jua | a tab, a chart's heading, a text button |
| button | 23 / 28, Jua | a primary or quiet button's label |
| note | 15 / 22 / 500 | a line under a making screen's title, and a bar's words and actions |
| secondary | 13 / 18 / 400 | a sheet's body, a line under a title, a card row's back |
| caption | 13 / 18 / 400 | a row's second line, a note, an error |
| section | 13 / 18 / 600 | a section label, a field's label, a chip |
| micro | 13 / 18 / 400 | a small note: the tab bar's labels, the day bars' figures and labels, a chart's scale |
| lead | 17 / 25 / 500 | the line under the title of study's stop card |
| offer | 14 / 20 / 600 | an action offered in passing: study's "안내 다시 보기" |
| count | 16 / 20 / 500, tabular digits | study's count beside its bar, the cards done at 800 |
| front | 42 / 50 / 800, −0.6 | a study card's front, in Pretendard |
| previousFront | 30 / 38 / 800, −0.6 | the front of the card answered just before |
| previousBack | 19 / 28 / 500 | its back |
| back | 20 / 28 / 600 | a study card's back |
| wholeFront | 20 / 28 / 700 | a 글's front on a whole card ([ADR 0145](../adr/0145-redraw-the-screens-for-the-coral-mascot-rounder-with-one-current-tab-two-chart-colours-and-one-way-out-of-an-empty-state.md)) |
| wholeAdded | 18 / 26 / 600 | the part the reveal adds to a whole card |
| settingsTitle | 28 / 36 / 700 | 설정's title on its first page |
| settingsBar | 17 / 24 / 600 | a settings page's title in its bar |
| settingsRow | 17 / 24 / 400 | a settings row's title and value |
| settingsNote | 14 / 21 / 400 | a settings group's header and note, a row's second line, where sync stands under the email |

The web's intro page alone has four more, in Pretendard and in `rem`, each growing with the window between a phone's size and a wide screen's ([ADR 0383](../adr/0383-open-the-intro-page-at-the-root-to-a-visitor-with-no-session-through-the-proxy.md)): `intro-title` from 46 to 94 at 800, `intro-heading` from 34 to 58 at 800, `intro-body` from 18 to 24 at 500, and `intro-action`, its button's, from 20 to 28 at 800.

### Scales

- **Spacing**, `AppSpace`: `s4` to `s40` (4, 8, 12, 16, 20, 24, 28, 32, 40); the screen gutter `gutter` (20), the gap between rows `rowGap` (12), between sections `sectionGap` (28). On the web, Tailwind's 4 px steps (`5` is 20).
- **Radii**, `AppRadius` and the web's `rounded-*` ([ADR 0147](../adr/0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md)): `panel` 40, `sheet` 32, `card`, `previous` and `group` 28, `bar`, the tab bar's, 28, `button` 24, `row` 22, `field`, and a header's button of an icon alone, 18, `chip` and `menu` 16, `cover` 14, a note's cover inside a row, and `settingsGroup` 14, a group of 설정's.
- **Heights**, `AppSize`: `cta` and `button` 64 ([ADR 0145](../adr/0145-redraw-the-screens-for-the-coral-mascot-rounder-with-one-current-tab-two-chart-colours-and-one-way-out-of-an-empty-state.md)), `field` 50, `search` 48, `tapTarget` 44 at least, `tabBar` 66, `headerButton` 48, `cover` 56, a note's cover on its row, `coverPreview` 96, in 새 노트 and the photo in 노트 꾸미기, `coverChoice` 62, one to choose, 설정's `settingsRow` 54, `settingsAccount` 84, `avatar` 50, `settingsIcon` 24 and `settingsChevron` 17, `listedPhoto` 96 ([ADR 0175](../adr/0175-show-every-card-whole-in-a-note-s-card-list-and-mark-what-study-hides-with-one-hatch.md)), `checkIcon` 14, `coachDot` 6 and `coachDotCurrent` 16 long, `menuElevation` 12; the brand's `stackedLockupWidth` 150; `smallScreen` 640, the height up to which a screen is small, and `smallScreenWordsTop` 18 ([ADR 0379](../adr/0379-draw-home-s-mascot-at-68-on-a-screen-no-higher-than-640-and-close-its-gaps-so-the-action-shows-whole.md)); and the mascot's `mascotSmall` 68, 홈's on a small screen, and `mascotHero` 140, 홈's on the hill ([ADR 0193](../adr/0193-make-home-one-screen-of-sky-over-ground-with-the-mascot-on-a-hill-the-streak-s-days-and-one-action.md)). The coach's mascot (56), hand (44) and touch ring (40) are `StudyStyle`'s ([ADR 0166](../adr/0166-draw-no-mascot-during-a-study-session-let-it-present-the-coach-with-a-back-and-a-next-and-a-tilted-hand-and-fill-an-empty-day-s-bar.md)).
- **Edges**, `AppShadow` ([ADR 0147](../adr/0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md)): a hard offset with no blur, its heights `AppSize`'s: `edgeCard` 6 for a quiet button, `edgeButton` 7 for a primary, `edgeRow` 5 for a row that is pressed and the tab bar, and none for a card or a group ([ADR 0349](../adr/0349-raise-only-what-is-pressed-and-draw-each-shared-part-in-one-shape.md)), in `edge` or the object's own darker colour; `edgePressed` 2 is what a press leaves.

### Fonts

- Pretendard 1.3.9, Regular to ExtraBold, bundled under `app/assets/fonts/` with its OFL licence and read by the web app from there; nothing is downloaded at run time. The files are `public/static/*.otf` of `Pretendard-1.3.9.zip` from the v1.3.9 release of github.com/orioncactus/pretendard (SHA-256 `04be351a74d6bf7d60c480a3087e51d185485d35a52023142af1df19eb8c428a`), each byte-identical to the npm package `pretendard@1.3.9`, whose tarball matches the registry's sha512 integrity. The release page publishes no checksum, so that cross-check stands in for one. The mover is the PM, by the same verification.
- Jua, from the commit of github.com/google/fonts named in `app/pubspec.yaml`, is bundled beside it with its licence in `OFL-Jua.txt`, and read by the web from there. It draws only what we write, in the styles the type table marks; everything a user wrote is Pretendard, always ([ADR 0147](../adr/0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md)). A character it lacks falls back to Pretendard ExtraBold: the web declares it at 800 with `font-synthesis: none`, and the phone asks for its own w400, which Flutter does not thicken, and falls back to `PretendardExtraBold`, a family of that one face.

### Google's button

Google sign-in is Google's own button, drawn to its Sign in with Google branding guidelines (developers.google.com/identity/branding-guidelines, read 2026-10-15 and again 2026-11-04) rather than to the tokens: `GoogleButtonStyle` in `app/lib/account/src/google_button.dart` holds its light and dark fill, stroke and label colours, its 14/20 label in Google Sans Medium, its 20 px mark, its spacing per platform, and the 48 height Apple's button shares, the web's `--spacing-google-height` ([ADR 0194](../adr/0194-draw-google-s-and-apple-s-sign-in-buttons-48-tall-with-their-content-centred-and-keep-one-apple-nonce-until-a-sign-in-spends-it.md), [ADR 0024](../adr/0024-one-voice-and-a-sheet-action-rule.md)). Only `account` draws it, so it lives there, not in `design/`.

- The "G" mark under `app/assets/google/` is cropped, unscaled and unrecoloured, from the icon-only "Square" Android and Web PNGs of the light and dark themes, at 1x to 4x, in Google's asset bundle `https://developers.google.com/static/identity/images/signin-assets.zip` (SHA-256 `ba884069e12093b06bcfd776915081254a7c95094b80d50be2c5dc6bac1c1da1`, downloaded 2026-10-15).
- The bundle carries no licence file. Its use is governed by the branding guidelines, which require the standard-colour mark and forbid its modification, and by Google's Guidelines for Third Party Use of Google Brand Features, which the guidelines name for any use they do not cover; the guidelines page's own text is under CC BY 4.0.
- The label's font is Google Sans Medium, which the guidelines' Font section names for the button. `app/assets/fonts/GoogleSans-Medium.ttf`, which the phone bundles, and `GoogleSans-Medium.woff2`, which the web serves, are a subset of Google's variable `GoogleSans[GRAD,opsz,wght].ttf` at the commit and SHA-256 `app/pubspec.yaml` names: pinned at weight 500, its optical size and grade at their defaults, and cut to Basic Latin and the characters of the button's labels, a Modified Version the SIL Open Font License 1.1 in `OFL-GoogleSans.txt` permits, since the font has no Reserved Font Name. Google Sans has no Hangul, so a Korean label's other characters fall back to Pretendard.
- `tools/fonts/google_sans.py` writes both files with fontTools' instancer and subsetter, the tools of the font's own maintainers, at the fontTools and Brotli releases `tools/fonts/uv.lock` pins with each file's hash: `uv run --project tools/fonts --locked python tools/fonts/google_sans.py` from the repository's root. It fetches Google's file through `tools/fonts/font_source.py`, which keeps it in `$XDG_CACHE_HOME/knowno/fonts` (`~/.cache/knowno/fonts`), outside the repository so no checkout holds a copy, one file per SHA-256: a run downloads only on a miss, retries a transient failure (a timeout, a 429 or a 5xx) three times with a doubling pause, and fails on another hash, a cache hit included. CI restores that directory with `actions/cache`, keyed on the hash of `google_sans.py`, which holds the commit and the SHA-256. The script also fails when a label it covers is no longer in its source file. `scripts/check-generated.ts` reruns it and fails when either file differs. Dependabot proposes fontTools and Brotli bumps, which land with the rewritten files; the full variable file is never committed.
- The web declares the WOFF2 in the root layout through `web/src/styles/fonts/` without preloading it, so only a page drawing the button fetches it.
- At a large text size the label keeps its font and grows with the text scale, wraps only between words, and the button grows to hold it with 8 above and below, from 48 at the least, as the app's other buttons do from 64 ([`principles.md`](principles.md) §Nothing clipped); the mark keeps its 20 px and the padding its values. The guidelines' Size section lets the button scale as long as the mark keeps its aspect ratio, and its "Incorrect button design" section asks for the "G" "with fixed padding and size"; it names no rule for a label's wrapping or for a system text size. On iOS Apple's system button draws its own title and the app gives it Google's height ([`account.md`](../account.md), [ADR 0187](../adr/0187-make-apple-s-sign-in-button-as-tall-as-google-s-when-a-large-text-size-grows-google-s.md), [ADR 0194](../adr/0194-draw-google-s-and-apple-s-sign-in-buttons-48-tall-with-their-content-centred-and-keep-one-apple-nonce-until-a-sign-in-spends-it.md)).

### Theme choice

The user picks 시스템 (the default), 라이트 or 다크 on 설정's "화면" page. The choice is stored on the device with `shared_preferences`, read before the first frame, and applied at once. The web's is [`web.md`](../web.md)'s.

## Rationale

- [ADR 0147](../adr/0147-draw-both-clients-in-cobalt-with-solid-surfaces-on-hard-edges-jua-for-what-we-write-and-pretendard-for-what-a-user-wrote.md) records the cobalt palette, why `accent` is apart from `primary`, why an edge is decoration, why Jua draws only what we write, and why the phone asks for Jua's own weight.
- [ADR 0151](../adr/0151-draw-the-previous-study-card-as-one-centred-scrolling-column-on-a-grade-line-put-the-mascot-between-the-cards-finish-on-a-hero-panel-and-redraw-the-record.md) records the grade line, the 기록 tab's redraw, and why the heat steps' second step is darker than the owner's.
- [ADR 0145](../adr/0145-redraw-the-screens-for-the-coral-mascot-rounder-with-one-current-tab-two-chart-colours-and-one-way-out-of-an-empty-state.md) records the rounder system, the two chart colours and why a fill under 3:1 is carried by its label, and a deck tile with no colour.
- [ADR 0139](../adr/0139-draw-both-clients-around-the-coral-mascot-with-warm-colour-tokens-and-rounder-taller-buttons.md) records the warm tokens, why 모른다 moved to a crimson, and the rounder, taller buttons.
- [ADR 0119](../adr/0119-draw-every-screen-from-one-radius-scale-one-chip-three-type-sizes-a-press-dim-and-three-haptics-and-a-hidden-blank-as-an-empty-underlined-gap.md) records why the web's tokens moved with the app's.
- [ADR 0103](../adr/0103-give-each-deck-an-icon-and-a-colour-stored-as-two-unchecked-keys-and-drawn-on-its-tile-in-place-of-the-initial.md) records the deck palette and why it holds no green or red.
- [ADR 0104](../adr/0104-draw-the-streak-flame-in-five-stages-by-the-streak-s-days-burning-at-every-stage.md) recorded the streak flame's five stages; ADR 0151 records why the flame went.
- [ADR 0027](../adr/0027-draw-both-clients-in-the-smartman-brand-and-the-v2-screens.md) records Pretendard and the token values with the three adjusted for contrast; issue #72 records them as the PM decided them on 2026-10-15.
- [ADR 0021](../adr/0021-type-and-spacing-scales-and-a-shared-component-layer.md) records why the scales sit in the theme file; issue #58 records the scales as the PM decided them on 2026-10-15.
- [ADR 0024](../adr/0024-one-voice-and-a-sheet-action-rule.md) records why Google sign-in is Google's button with the bundle's PNG mark; issue #64 records it as the PM decided it.
- [ADR 0194](../adr/0194-draw-google-s-and-apple-s-sign-in-buttons-48-tall-with-their-content-centred-and-keep-one-apple-nonce-until-a-sign-in-spends-it.md) records why Google's and Apple's sign-in buttons share a 48 height.
- [ADR 0011](../adr/0011-shared-app-theme-bundled-font-and-today-builder.md) records why the theme is one file with a token extension, why the font is bundled, and why the choice is stored in `shared_preferences`.

## Open questions

None.
