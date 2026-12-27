import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_search_field.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../sharing/sharing.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'deck_screen.dart';
import 'list_header.dart';
import 'new_deck.dart';

/// The 노트 tab, the first screen of its own navigator: "노트" with "새 노트"
/// and, with sharing, a ⋯ that opens the public decks; the 노트 검색 field,
/// which keeps the decks whose name holds it, ignoring case; and every
/// deck's row, which opens its screen above the menu, or, with no deck, one
/// sentence over the primary that makes one.
class NotesTab extends ConsumerStatefulWidget {
  const NotesTab({super.key});

  @override
  ConsumerState<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends ConsumerState<NotesTab> {
  var _query = '';

  /// The deck whose screen was opened last: the one a study that has just
  /// ended was of.
  DeckId? _opened;

  /// Opens [deck]'s screen on this tab's navigator.
  void _open(Deck deck, {bool addingCard = false}) {
    setState(() => _opened = deck.id);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeckScreen(deck: deck, addingCard: addingCard),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final sharing = ref.watch(sharingServiceProvider);
    final read = ref.watch(decksProvider).value;
    final decks = read ?? const <Deck>[];
    final counts = ref.watch(cardCountsProvider).value ?? const {};
    final query = _query.trim().toLowerCase();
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
                    child: Text(l10n.browsePublicDecks),
                  ),
                ],
              ),
      ),
      search: decks.isEmpty
          ? null
          : AppSearchField(
              hint: l10n.searchDecks,
              onChanged: (query) => setState(() => _query = query),
            ),
      body: [
        if (read != null && read.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.s16,
                children: [
                  Text(
                    keepWords(l10n.emptyHomeTitle),
                    semanticsLabel: l10n.emptyHomeTitle,
                    textAlign: TextAlign.center,
                    style: AppType.body.copyWith(color: colors.muted),
                  ),
                  AppButton(
                    label: l10n.newDeckTitle,
                    size: AppButtonSize.cta,
                    onPressed: () => openNewDeck(context, _open),
                  ),
                ],
              ),
            ),
          ),
        if (shown.isEmpty && query.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
              child: Text(
                keepWords(l10n.noDeckMatches),
                semanticsLabel: l10n.noDeckMatches,
                textAlign: TextAlign.center,
                style: AppType.body.copyWith(color: colors.muted),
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

/// "오늘 n", its number alone in the accent, when a session over the deck
/// would study any card now, and the reason when the count cannot be read.
class _Today extends StatelessWidget {
  const _Today({required this.count});

  final TodayCount count;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return switch (count) {
      TodayCounted(:final total) when total > 0 => _CountText(
        message: AppLocalizations.of(context).todayCount,
        count: '$total',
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
