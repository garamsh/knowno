import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart';
import '../../deck/deck.dart';
import '../../design/app_menu.dart';
import '../../design/app_icon.dart';
import '../../design/app_search_field.dart';
import '../../design/empty_state.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../sharing/sharing.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'deck_screen.dart';
import 'exam_days.dart';
import 'exam_row.dart';
import 'list_header.dart';
import 'new_deck.dart';
import 'open_exam.dart';

/// The 노트 tab, the first screen of its own navigator: "노트" with "새 노트"
/// and, with sharing, a ⋯ that opens the public decks; the 노트 검색 field,
/// which keeps the decks whose name holds it, ignoring case; and every
/// deck's row, which opens its screen above the menu, or, with no deck, a
/// [SliverEmptyState] whose action makes one.
class NotesTab extends ConsumerStatefulWidget {
  const NotesTab({super.key});

  @override
  ConsumerState<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends ConsumerState<NotesTab> {
  final _search = TextEditingController();

  /// The deck whose screen was opened last: the one a study that has just
  /// ended was of.
  DeckId? _opened;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Opens [deck]'s screen on this tab's navigator.
  void _open(Deck deck) {
    setState(() => _opened = deck.id);
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => DeckScreen(deck: deck)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sharing = ref.watch(sharingServiceProvider);
    final read = ref.watch(decksProvider).value;
    final decks = read ?? const <Deck>[];
    final counts = ref.watch(cardCountsProvider).value ?? const {};
    final examOpen = ref.watch(examOpenProvider);
    // Read before a tap asks it.
    if (examOpen) ref.watch(paidPlanProvider);
    final exam = examOpen ? ref.watch(examProvider) : null;
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final deck in decks)
        if (deck.name.toLowerCase().contains(query)) deck,
    ];
    return ScreenSkeleton(
      topLevel: true,
      title: l10n.tabNotes,
      actions: ListHeaderActions(
        label: l10n.newDeck,
        icon: AppGlyph.noteAdd,
        onPressed: () => openNewDeck(context, _open),
        menu: sharing == null
            ? null
            : (
                tooltip: l10n.notesActions,
                items: [
                  MenuItemButton(
                    onPressed: () => Navigator.of(aboveMenu(context)).push(
                      MaterialPageRoute<void>(
                        builder: (_) => sharing.browseScreen(),
                      ),
                    ),
                    child: AppMenuLabel(l10n.browsePublicDecks),
                  ),
                ],
              ),
      ),
      search: decks.isEmpty
          ? null
          : AppSearchField(
              hint: l10n.searchDecks,
              controller: _search,
              onChanged: (_) => setState(() {}),
            ),
      body: [
        if (read != null && read.isEmpty)
          SliverEmptyState(
            first: true,
            title: l10n.emptyHomeTitle,
            action: (
              label: l10n.newDeckTitle,
              onPressed: () => openNewDeck(context, _open),
            ),
          ),
        if (shown.isEmpty && query.isNotEmpty)
          SliverEmptyState(
            title: l10n.noDeckMatches(_search.text.trim()),
            line: l10n.searchOtherWords,
            action: (
              label: l10n.clearSearch,
              onPressed: () => setState(_search.clear),
            ),
          ),
        // Held back until it is read, so it never says off and then on.
        if (decks.isNotEmpty && exam != null && exam.hasValue)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.rowGap),
              child: ExamModeRow(
                exam: switch (exam.value) {
                  null => null,
                  (:final date, :final deckIds) => (
                    date: date,
                    daysLeft: examDaysLeft(date, examToday(ref)),
                    notes: deckIds.length,
                  ),
                },
                onTap: () => unawaited(openExam(context, ref)),
              ),
            ),
          ),
        SliverList.list(
          children: [
            for (final deck in shown)
              ProgressCounter(
                key: ValueKey(deck.id),
                decks: DeckSelection(deck.id),
                builder: (context, progress) => _NoteRow(
                  deck: deck,
                  cardCount: counts[deck.id] ?? 0,
                  progress: progress,
                  opened: deck.id == _opened,
                  onOpen: () => _open(deck),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A deck's row. When the deck was [opened] last and has come further since,
/// its cover's paint spreads from what it was.
class _NoteRow extends StatefulWidget {
  const _NoteRow({
    required this.deck,
    required this.cardCount,
    required this.progress,
    required this.opened,
    required this.onOpen,
  });

  final Deck deck;
  final int cardCount;

  /// Null while it is read.
  final DeckProgress? progress;
  final bool opened;
  final VoidCallback onOpen;

  @override
  State<_NoteRow> createState() => _NoteRowState();
}

class _NoteRowState extends State<_NoteRow> {
  double? _from;

  @override
  void didUpdateWidget(_NoteRow old) {
    super.didUpdateWidget(old);
    final (before, now) = (old.progress?.painted, widget.progress?.painted);
    if (before != now) {
      _from = widget.opened && before != null ? before : null;
    }
  }

  @override
  Widget build(BuildContext context) => DeckRow(
    deck: widget.deck,
    cardCount: widget.cardCount,
    onOpen: widget.onOpen,
    painted: widget.progress?.painted ?? 0,
    paintedFrom: _from,
    today: TodayCounter(
      decks: DeckSelection(widget.deck.id),
      builder: (context, count) => _Today(count: count),
    ),
    progress: _NoteProgress(
      progress: widget.progress,
      cardCount: widget.cardCount,
    ),
  );
}

/// [message], a string whose count is given it as [_mark], in [style] with
/// [count] in its place in [strong].
class _CountText extends StatelessWidget {
  const _CountText({
    required this.message,
    required this.count,
    required this.style,
    required this.strong,
  });

  final String Function(String count) message;
  final String count;
  final TextStyle style;
  final TextStyle strong;

  static const _mark = '\u{F0000}';

  @override
  Widget build(BuildContext context) {
    final [before, after] = message(_mark).split(_mark);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: before),
          TextSpan(text: count, style: strong),
          TextSpan(text: after),
        ],
      ),
    );
  }
}

/// "볼 카드 n", its number alone in the accent, when a card of the deck waits
/// to be reviewed today, and the reason when the count cannot be read.
class _Today extends StatelessWidget {
  const _Today({required this.count});

  final TodayCount count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return switch (count) {
      TodayCounted(:final due) when due > 0 => _CountText(
        message: AppLocalizations.of(context).todayCount,
        count: '$due',
        style: AppType.caption.copyWith(color: colors.muted),
        strong: AppType.bodyStrong.copyWith(color: colors.accent),
      ),
      TodayUnavailable(:final message) => Tooltip(
        message: message,
        child: Semantics(
          label: message,
          child: AppIcon(AppGlyph.alert, color: colors.muted),
        ),
      ),
      TodayCounted() || TodayPending() => const SizedBox.shrink(),
    };
  }
}

/// A deck row's "n장 중 m장 익힘", its count in bold ink: the mastered cards,
/// or, while none is and some are studied, "n장 중 m장 외우는 중". "n장" alone
/// while the progress is read, and for a deck with no card.
class _NoteProgress extends StatelessWidget {
  const _NoteProgress({required this.progress, required this.cardCount});

  final DeckProgress? progress;
  final int cardCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final quiet = AppType.caption.copyWith(color: colors.muted);
    final progress = this.progress;
    if (progress == null || progress.total == 0) {
      return Text(l10n.deckRowCards(cardCount), style: quiet);
    }
    final learning = progress.mastered == 0 && progress.learning > 0;
    return _CountText(
      message: (count) => learning
          ? l10n.deckLearning(progress.total, count)
          : l10n.deckMastered(progress.total, count),
      count: l10n.deckProgressCount(
        learning ? progress.learning : progress.mastered,
      ),
      style: quiet,
      strong: TextStyle(color: colors.ink, fontWeight: FontWeight.w700),
    );
  }
}
