# Design frames

The layouts screens are built from on the phone and the web: each frame's parts in order, its tokens and the component that draws it. A screen names the frame it uses and describes only what is its own.

## Current decisions

Values are [`theme.md`](theme.md)'s tokens and components [`components.md`](components.md)'s. A screen that needs a layout no frame gives proposes one here first.

Each frame's image is drawn from the phone's components in light at 390 wide by `app/test/screenshots/design_shots_test.dart`, written by `make design-shots` and checked by `make test-app` ([`checks.md`](checks.md) §Frame images). The web's table has none, since the phone draws no table, and §Settings has none.

### Screen skeleton

The frame of a screen the user lands on: the 노트 tab, and the deck screen.

![Screen skeleton on a pushed screen: the way back, the name the user wrote and the screen's buttons on one row, the always-shown search, a section label over a group of rows, and the pair of bottom actions at the foot with the primary last.](images/screen-skeleton.png)
![Screen skeleton on a tab's first screen: the title and the button on one row with no way back, then the search and the group.](images/screen-skeleton-top-level.png)
![Screen skeleton at the largest text size: the title grows beside the buttons, which stay their size by its first line, the search and rows grow, and the bottom pair stacks with the primary last.](images/screen-skeleton-largest-text.png)

The images show the own action alone: the ⋯ is `ListHeaderActions`, which belongs to `home/`.

1. Header, one row, `ScreenHeader` ([ADR 0364](../adr/0364-stand-every-screen-s-title-back-and-buttons-on-one-row.md)): the way back, where the screen was entered, the title (`deckTitle` for a tab, `deckName` for a name the user wrote), and at its end the screen's own action, an icon alone `AppSize.headerButton` square, then ⋯ holding the other actions (`ListHeaderActions`). The web draws the note's action as `AppButton` tonal at size `header` with its words; both clients have the action beside the ⋯ ([ADR 0248](../adr/0248-meet-malangi-on-home-alone-offer-the-chat-once-a-day-in-a-bubble-over-the-mascot-and-open-it-naming-no-note.md), which put it back on the web where [ADR 0205](../adr/0205-draw-malangi-at-the-edge-of-the-notes-a-note-and-the-record-on-the-web-name-the-note-a-chat-opens-from-add-by-hand-from-the-menu-and-attach-photos-to-a-message.md) had moved it into the ⋯). The title's first line and the buttons stand at the same height with or without a way back. A long name takes two lines, then an ellipsis, and the buttons stay by the first; a screen reader reads it whole. The title grows with the system text size to 2.0 and no further.
2. Search, where the screen lists what a user made: always shown under the header, `AppSize.search` high (`AppSearchField`).
3. Body: groups and rows (§Group and section), `AppSpace.sectionGap` between groups.
4. The primary, where the screen has one: in `BottomActions` at the foot, or inside the card it acts on.

The phone draws it as `ScreenSkeleton` (`app/lib/design/screen_skeleton.dart`), with a slot for each part above: `title` (with `userTitle` for a name the user wrote), `actions`, `search`, `body` as slivers and `bottom`. A tab's first screen (`topLevel`) has no way back and scrolls its row with the content; any other screen keeps the row above what scrolls. The 분석 tab, the 노트 tab, the deck screen, the 라벨 screen, 둘러보기 and a public deck use it. These keep their own layout, each for a reason the slots cannot hold:

- 홈 (`home_tab.dart`): the day's hero on its sky with the profile button, no title, list or primary of the frame.
- Chat with 말랑이 (`chat_screen.dart`): a header with the character's face, a reversed list that grows from its foot and a composer, not a title over a body.
- Study (`study_screen.dart`), the card preview (`card_preview_screen.dart`), the card editor (`card_editor_screen.dart`) and the spreadsheet import (`spreadsheet_import_screen.dart`): a top row of their own. The preview's is the skeleton's `ScreenHeader` with a close in the way back's place; the editor's holds a close and "미리보기" in words, with its title at the head of its form, since beside that button a title would have no room at a large text size.
- Photo import (`photo_import/`, with the photo viewer): a full-screen flow with a close in its top bar and a bottom bar of its own table.
- The daily-minutes screen (`daily_minutes_sheet.dart`): the picker, a sheet or a screen with its two buttons, the screen's title a `ScreenTitle` at the head of its list.
- Sign-in and sign-in by email: shown before the user is signed in; sign-in by email has its `ScreenTitle` under the way back.

The web draws it as `ScreenSkeleton` (`web/src/design/screen-skeleton.tsx`) with the same slots but the foot's: `title` (with `userTitle`), `actions`, `search` and the body as children. The shell's `main` holds the gutters, `AppSpace.gutter` below 1024 px, so a slot sets none of its own; the slots are `AppSpace.s16` apart and the body's groups `AppSpace.sectionGap`. The web has no back bar, so a `topLevel` screen is one a menu opens, 분석 and 노트, and the 노트 page, whose actions make the bar above its name, is not. A tab bar sits at the web's foot, and no web screen has a primary there, so the component has no `bottom` slot until one does; a note's study button stays at the top of its body. These keep their own layout on the web, for the phone's reasons or because the web has no such screen: 홈, the chat with 말랑이 and study, and the authoring screens, which open over the page as full-screen dialogs (`web-decks.md`).

Horizontal edges are `AppSpace.gutter` throughout. The 노트 tab and the deck screen use it ([ADR 0172](../adr/0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md)).

### Settings

설정 and each page it opens, on the phone ([ADR 0369](../adr/0369-draw-settings-as-a-phone-s-own-settings-with-a-few-rows-that-open-the-rest.md)): `SettingsPage`, `SettingsGroup` and `SettingsRow` (`app/lib/design/settings_list.dart`). The web draws them with `web/src/design/settings-list.tsx` in place of `ScreenSkeleton`. A screen reached from a settings row that is not itself a list of settings keeps its own frame. These pages keep their own title and bar in place of `ScreenHeader` (§Screen skeleton).

1. Bar, `AppSize.bar` high: the way back and the title centred in `settingsBar`. The first page has the way back alone, and its title under it in `settingsTitle`.
2. Body on `settingsGround`: groups `AppSpace.s20` apart, inset `AppSpace.s16` at the sides.
3. Group: `settingsGroup` on the `settingsGroup` radius, with no border and no shadow; its rows split by a hairline, indented `AppSpace.s16`, or past the drawings where its rows have them. A header over a group and a note under it, both optional, are in `settingsNote`, muted.
4. Row, `AppSize.settingsRow` high at the least: an optional line drawing, `AppSize.settingsIcon`; the title in `settingsRow`; the value in `muted` at the end, under the title where the two do not fit one line; then a chevron in `settingsChevron` where it opens a page, a switch, or a check on the one chosen. A row that ends something is in the destructive colour.

A row says a name and a value. A sentence that explains goes on the page the row opens, as a group's note.

### List row

One row of a list or a group: `AppListRow`.

![List row: a title with a leading icon, a second line and a chevron; a title alone; and a destructive row in red, each its own surface a row gap apart.](images/list-row.png)

1. Leading widget, optional, only where [`brand.md`](brand.md) §Icons allows one.
2. Title in `bodyStrong`, `ink` (red for a destructive row).
3. Second line, optional, in `caption`, `muted`, only where the title alone does not say what happens ([`copy.md`](copy.md) §Forms).
4. Trailing widget, optional: a chevron that leads on, a check, a switch, a value.

Inset `AppSpace.s16` at the start and `AppSpace.s12` elsewhere, `AppSpace.s12` between the parts; read as one node. Alone, a row is its own `surface` on the `row` radius, `AppSpace.rowGap` below it, over `edgeRow` where it is pressed and flat where it only tells ([ADR 0349](../adr/0349-raise-only-what-is-pressed-and-draw-each-shared-part-in-one-shape.md)). A row with a layout of its own (a card row, a skeleton row) is `AppRowSurface` around it.

### Group and section

Rows that share one meaning: a settings section, a note's cards, one 칸 of a card.

![Group and section: two groups, each under its own section label, on one surface with a hairline between rows and a switch and a value as trailing widgets, a section gap apart.](images/group-and-section.png)

1. Section label, optional: `AppSectionLabel`, in `section`, `muted`, read as a heading, inset `AppSpace.s4` with `AppSpace.s8` below it.
2. Group: `AppGroup` (`SliverAppGroup` for a long list), one flat `surface` on the `group` radius ([ADR 0349](../adr/0349-raise-only-what-is-pressed-and-draw-each-shared-part-in-one-shape.md)); its rows split by a `hairline` 1 px high, indented `AppSpace.s16`, under all but the first. A row inside draws no surface and no gap of its own.

One group per meaning; groups stand `AppSpace.sectionGap` apart. Inside a group a hairline separates the rows, never a border on each field.

### Table

Rows of the same columns an operator compares and pages through: the web admin area's users, notes and plans ([ADR 0181](../adr/0181-list-every-user-in-admin-as-a-paged-table-filtered-by-plan-and-status-with-the-one-chosen-beside-it-and-give-plans-and-admins-a-page-each.md)), drawn by `admin-table.tsx`. The phone has none. The admin area draws it flat, bordered and denser, its rows 40 px high, in its own tokens ([ADR 0281](../adr/0281-draw-the-admin-area-dense-and-flat-in-pretendard-under-a-grouped-side-menu-one-page-per-job.md)).

1. Filters, optional, above it: the list's search and native selects, each `search` high in its outline, wrapping.
2. The table: one flat `surface` on the `group` radius; a header row of column names in `section`, `muted`; its rows split by a `hairline`; the row a side panel shows on the ground. A row that opens something is pressed as one.
   - **Alignment**, set per column, its header and its cells alike: a short categorical column drawn as chips, such as a plan or a state, centred; a number, such as a count, aligned to the end in tabular figures; text, such as an email, a name or a date, at the start. A card below 1024 px keeps every value at the start.
3. The pager, optional, under it: "first–last / total" in `caption` and, at its end, the arrow to the page before, "page / pages" and the arrow to the page after. "page / pages" opens the first, the last and the pages beside the current one, the current marked.

Below 1024 px the header row goes, and each row is a card of its own, as a row alone is (§List row): a `surface` on the `row` radius over `edgeRow`, `AppSpace.rowGap` apart, its first cell on a line of its own and the others wrapping under it, each naming what it holds before its value.

### Sheet and dialog

Every modal on the phone: `AppSheet` opened by `showAppSheet`, but for the card that says a limit is met, `showMascotDialog` ([ADR 0362](../adr/0362-say-that-a-limit-is-met-as-the-thing-is-pressed-on-a-card-the-mascot-stands-on.md)); the web's dialogs follow the same parts.

![Sheet: a drag handle, a title, one sentence of body, a group of rows as content and one full-width primary action pinned at the foot, with no cancel.](images/sheet.png)
![Confirmation: a question title, the consequence in one sentence, then cancel and, last, the red final button.](images/sheet-confirm.png)

1. Drag handle, `AppSize.handle`.
2. Title in `title` (`deckName` when it holds a name the user wrote), named by [`copy.md`](copy.md) §Forms.
3. Body, optional: one or two sentences in `secondary`.
4. Content: rows (on `ground`), a field, a choice.
5. Actions, pinned above the keyboard, full width, the primary last; no cancel.

Insets `AppSpace.gutter` at the sides, `AppSpace.s12` above and `AppSpace.s16` below; the `sheet` radius; a blurred shadow, since a sheet floats. A confirmation is `showAppConfirm`: a question title, the consequence in one sentence, then a cancel and, last, the red `destructiveFinal` button. It may carry one optional quiet text button before the cancel, which does not close the sheet, used only where the consequence names something the user must act on elsewhere (today account deletion on a store plan, with 구독 관리); the consequence is then one sentence plus one naming it. The web's `Confirm` has no such button, since the web deletes no account.

### Form field

A field the user types in: `AppTextField`.

![Form field: a label above the field and a counter below it; and a second field with its error in a line below it.](images/form-field.png)

1. Label in `section`, `ink2`, once, above the field, starting on its left edge.
2. Field, `AppSize.field` high (`AppSize.search` for a search), its text in `body` inset `AppSpace.s16`, a hint inside.
3. Error in `caption` below, as [`copy.md`](copy.md) §Forms writes it; a counter below where a limit exists.

`AppSpace.s8` between label and field. Label, field and error are read as one.

### Empty and failure state

What a screen shows in place of content it has none of, or could not read.

![Empty state: the mascot, one sentence and the primary that leads out.](images/empty-state.png)
![Failure state: one sentence over 다시 시도, with no mascot.](images/failure-state.png)

1. Mascot, where [`brand.md`](brand.md) §Mascot names the moment: one, never beside an error's red.
2. One sentence, [`copy.md`](copy.md) §Forms's empty state or screen's error, wrapped between words.
3. The one action that leads out: an empty state's is the screen's primary before the first of what it holds, and a secondary button otherwise, as in study with nothing today ([ADR 0348](../adr/0348-say-what-is-missing-in-one-sentence-over-one-action-in-the-middle-of-the-screen.md)); a read failure's is "다시 시도" (`RetryButton` on the web).

A search with nothing found names what was searched, with no mascot, over the secondary "검색 지우기", which empties the field ([ADR 0348](../adr/0348-say-what-is-missing-in-one-sentence-over-one-action-in-the-middle-of-the-screen.md)).

## Rationale

- [ADR 0172](../adr/0172-make-a-note-with-the-choices-of-its-customization-head-the-notes-and-a-note-with-a-tonal-action-and-a-menu-over-an-always-shown-search.md) records the header's tonal action and ⋯ over an always-shown search.
- [ADR 0118](../adr/0118-name-each-concept-once-write-each-role-in-one-form-hold-every-screen-to-one-set-of-visual-details-and-redraw-settings-and-the-deck-screen-by-them.md) records one group of hairline rows per meaning.
- [ADR 0145](../adr/0145-redraw-the-screens-for-the-coral-mascot-rounder-with-one-current-tab-two-chart-colours-and-one-way-out-of-an-empty-state.md) records the shape of an empty state.
- [ADR 0348](../adr/0348-say-what-is-missing-in-one-sentence-over-one-action-in-the-middle-of-the-screen.md) records where it stands, its sizes and a search with nothing found.
- [ADR 0024](../adr/0024-one-voice-and-a-sheet-action-rule.md) records the sheet's action rule.
- The frames are the owner's direction of 2026-11-03 (#647).

## Open questions

None.
