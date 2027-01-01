import 'dart:async';

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart';
import '../../deck/deck.dart';
import '../../design/app_icon.dart';
import '../../design/app_menu.dart';
import '../../design/app_button.dart';
import '../../design/app_search_field.dart';
import '../../design/app_sheet.dart';
import '../../design/empty_state.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import 'above_menu.dart';
import 'add_card_sheet.dart';
import 'list_header.dart';
import 'open_exam.dart';
import '../../l10n/app_localizations.dart';
import '../../photo_import/photo_import.dart';
import '../../sharing/sharing.dart';
import '../../study/study.dart';

/// A deck's page, above the menu: the deck's name in the top row, with "카드
/// 추가" and "노트 설정" at its end, then, while the deck holds
/// a card, the card search, "이 노트 학습", the screen's one primary, and its
/// cards, each whole, as one group under a pinned row of their count and the
/// mastered count. A tap opens a card for editing; 노트 설정
/// renames, decorates, publishes or deletes the deck. While the deck holds no
/// card there is nothing to study.
class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key, required this.deck, this.addingCard = false});

  final Deck deck;

  /// Whether the screen opens on adding a card, as when the 오늘 tab's
  /// "카드 추가" opened it.
  final bool addingCard;

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Read before the add sheet shows it.
    unawaited(ref.read(photoImportsProvider)?.readAllowance());
    if (widget.addingCard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_addCard());
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final cards = ref.watch(cardsProvider(widget.deck.id));
    final sharing = ref.watch(sharingServiceProvider);
    final online = switch (ref.watch(onlineProvider)) {
      AsyncData(:final value) => value,
      _ => false,
    };
    final current = _stored(ref.watch(deckProvider(widget.deck.id)));
    final public = current.visibility.requested;
    final examOpen = ref.watch(examOpenProvider);
    // Read before a tap asks them.
    if (examOpen) {
      ref.watch(planLockedProvider);
      ref.watch(examProvider);
      ref.watch(cardCountsProvider);
    }
    final empty = switch (cards) {
      AsyncData(:final value) => value.isEmpty,
      _ => false,
    };
    return ScreenSkeleton(
      title: current.name,
      userTitle: true,
      actions: ListHeaderActions(
        label: l10n.newCard,
        icon: AppGlyph.cardAdd,
        onPressed: _addCard,
        menu: (
          tooltip: l10n.deckActions,
          items: [
            if (examOpen)
              MenuItemButton(
                onPressed: () =>
                    unawaited(openExam(context, ref, adding: widget.deck.id)),
                child: AppMenuLabel(l10n.examMode),
              ),
            MenuItemButton(
              onPressed: _rename,
              child: AppMenuLabel(l10n.rename),
            ),
            MenuItemButton(
              onPressed: () => _customize(current),
              child: AppMenuLabel(l10n.deckAppearance),
            ),
            if (sharing != null)
              MenuItemButton(
                onPressed: online
                    ? () => public
                          ? sharing.unpublish(aboveMenu(context), current)
                          : sharing.publish(
                              aboveMenu(context),
                              current,
                              openCard: _openCard,
                            )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppMenuLabel(public ? l10n.unpublish : l10n.publish),
                    if (!online)
                      Text(
                        keepWords(l10n.publishNeedsNetwork),
                        semanticsLabel: l10n.publishNeedsNetwork,
                        style: AppType.caption.copyWith(color: colors.muted),
                      ),
                  ],
                ),
              ),
            if (sharing != null && public)
              MenuItemButton(
                onPressed: online
                    ? () => sharing.changeSubject(aboveMenu(context), current)
                    : null,
                child: AppMenuLabel(l10n.changeDeckSubject),
              ),
            MenuItemButton(
              onPressed: _delete,
              child: AppMenuLabel(l10n.deleteDeck, color: colors.dontKnowText),
            ),
          ],
        ),
      ),
      search: cards.hasValue && !empty
          ? AppSearchField(
              hint: l10n.searchCards,
              controller: _search,
              onChanged: (_) => setState(() {}),
            )
          : null,
      body: switch (cards) {
        AsyncData(:final value) => [
          if (sharing != null && public)
            SliverToBoxAdapter(child: AiHiddenNotice(deck: widget.deck.id)),
          // While searching, the matches start under the search field; with
          // no card, the empty line is the screen's content.
          if (_search.text.trim().isEmpty && !empty)
            SliverPadding(
              padding: const EdgeInsets.only(bottom: AppSpace.s16),
              sliver: SliverToBoxAdapter(
                child: AppButton(
                  label: l10n.studyThisDeckPlain,
                  size: AppButtonSize.cta,
                  onPressed: _study,
                ),
              ),
            ),
          if (value.isEmpty)
            SliverEmptyState(
              first: true,
              title: l10n.noCards,
              action: (label: l10n.newCard, onPressed: _addCard),
            )
          else
            ..._cardList(l10n, value, visibility: current.visibility),
        ],
        AsyncError(:final error, :final stackTrace) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
              child: Center(
                child: Text(describeProviderError(l10n, error, stackTrace)),
              ),
            ),
          ),
        ],
        _ => const [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.s40),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
        ],
      },
    );
  }

  /// The pinned row of the cards' count and how many are mastered, or, while
  /// searching, of the count found alone, then, as one group, a row for each
  /// card whose studied text holds the search,
  /// ignoring case, each card whole; with none, that alone. Every 칸 is
  /// searched, revealed, since none is hidden from study.
  List<Widget> _cardList(
    AppLocalizations l10n,
    List<Card> cards, {
    required DeckVisibility visibility,
  }) {
    final query = _search.text.trim().toLowerCase();
    // Reading every card's text takes long enough to drop frames in a large
    // deck, so it is read only for a search.
    final rows = [
      for (final card in cards)
        if (query.isEmpty ||
            [card.front, card.back].any(
              (side) =>
                  describeContent(l10n, side).toLowerCase().contains(query),
            ))
          card,
    ];
    if (rows.isEmpty) {
      return [
        SliverEmptyState(
          title: l10n.noCardMatches(_search.text.trim()),
          line: l10n.searchOtherWords,
          action: (
            label: l10n.clearSearch,
            onPressed: () => setState(_search.clear),
          ),
        ),
      ];
    }
    return [
      PinnedHeaderSliver(
        child: _CardListHeader(
          deck: widget.deck.id,
          cards: rows.length,
          visibility: visibility,
          found: query.isNotEmpty,
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final card = rows[index];
            return CardBackRow(
              key: ValueKey(card.id),
              front: card.front,
              back: card.back,
              cells: card.cells,
              onOpen: () => _open(card),
            );
          },
        ),
      ),
    ];
  }

  /// Offers the ways to add a card over the menu, and opens the one chosen.
  Future<void> _addCard() async {
    final imports = ref.read(photoImportsProvider);
    unawaited(imports?.readAllowance());
    final way = await showAddCardSheet(
      aboveMenu(context),
      photos: ref.read(photoImportProvider) != null,
      imports: imports,
      clock: ref.read(studyClockProvider),
    );
    if (!mounted) return;
    switch (way) {
      case AddCardWay.photo:
        await _import(photoImportProvider);
      case AddCardWay.pdf:
        await _import(pdfImportProvider);
      case AddCardWay.spreadsheet:
        await importFromSpreadsheet(aboveMenu(context), widget.deck.id);
      case AddCardWay.byHand:
        await _open(null);
      case null:
        return;
    }
  }

  /// Starts the import [provider] holds for this deck. When it saved into another deck, that
  /// deck's list replaces this one; when the user chose to add the cards
  /// another way instead, that way opens here.
  Future<void> _import(Provider<PhotoImport?> provider) async {
    final import = ref.read(provider);
    if (import == null) return;
    final navigator = Navigator.of(context);
    final outcome = await import(aboveMenu(context), widget.deck.id);
    if (!mounted) return;
    switch (outcome) {
      case PhotoImportSaved(:final deck) when deck.id != widget.deck.id:
        await navigator.pushReplacement(
          MaterialPageRoute<void>(builder: (_) => DeckScreen(deck: deck)),
        );
      case AddByHandInstead():
        await _open(null);
      case AddFromSpreadsheetInstead():
        await importFromSpreadsheet(aboveMenu(context), widget.deck.id);
      case PhotoImportSaved() || null:
        return;
    }
  }

  /// The deck as [stored] holds it now, so a rename or a publish made here
  /// or synced in shows; the deck the screen opened on until it is read.
  Deck _stored(AsyncValue<Deck?> stored) => switch (stored) {
    AsyncData(value: final deck?) => deck,
    _ => widget.deck,
  };

  void _openCard(CardId id) {
    final cards = ref.read(cardsProvider(widget.deck.id)).value ?? const [];
    final card = cards.where((card) => card.id == id).firstOrNull;
    if (card != null) unawaited(_open(card));
  }

  /// The deck's name as stored now.
  String get _name => _stored(ref.read(deckProvider(widget.deck.id))).name;

  void _study() =>
      unawaited(openStudy(aboveMenu(context), DeckSelection(widget.deck.id)));

  Future<void> _open(Card? card) => Navigator.of(aboveMenu(context)).push(
    MaterialPageRoute<void>(
      builder: (_) => CardEditorScreen(
        deck: Deck(
          id: widget.deck.id,
          name: _name,
          createdAt: widget.deck.createdAt,
          updatedAt: widget.deck.updatedAt,
        ),
        card: card,
        preview: (cells) => CardPreviewScreen(cells: cells),
      ),
    ),
  );

  Future<void> _rename() async {
    final repository = ref.read(deckRepositoryProvider);
    final l10n = AppLocalizations.of(context);
    final name = await showNameSheet(
      aboveMenu(context),
      title: l10n.renameDeck,
      action: l10n.save,
      initial: _name,
    );
    if (name == null || !mounted) return;
    await reportingFailure(context, () async {
      await repository.renameDeck(widget.deck.id, name);
    });
  }

  /// Opens 노트 꾸미기 on [deck] as stored now.
  Future<void> _customize(Deck deck) =>
      showDeckAppearanceSheet(aboveMenu(context), deck: deck);

  Future<void> _delete() async {
    final repository = ref.read(deckRepositoryProvider);
    await reportingFailure(context, () async {
      final cardCount = await repository.countCards(widget.deck.id);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final confirmed = await showAppConfirm(
        aboveMenu(context),
        title: l10n.deleteDeckTitle(_name),
        titleWritten: true,
        consequence: l10n.deleteDeckBody(cardCount),
        confirmLabel: l10n.delete,
      );
      if (!confirmed) return;
      await repository.deleteDeck(widget.deck.id);
      if (mounted) Navigator.of(context).pop();
    });
  }
}

/// The row pinned above the card list: "카드 n", read as a heading, with how
/// many are mastered once read and "공개" while the deck is published.
class _CardListHeader extends StatelessWidget {
  const _CardListHeader({
    required this.deck,
    required this.cards,
    required this.visibility,
    required this.found,
  });

  final DeckId deck;
  final int cards;
  final DeckVisibility visibility;

  /// Whether [cards] counts what a search found, which stands alone: how many
  /// of the note are mastered is not of the cards under it.
  final bool found;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final quiet = AppType.secondary.copyWith(color: colors.ink2);
    return ColoredBox(
      color: colors.ground,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s4,
          AppSpace.s4,
          0,
          AppSpace.s4,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: AppSpace.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.cardsHeading(cards),
                    style: AppType.label.copyWith(color: colors.ink),
                  ),
                ),
                if (!found) ...[
                  TodayCounter(
                    decks: DeckSelection(deck),
                    builder: (context, count) => switch (count) {
                      TodayCounted(:final due) when due > 0 => _Due(
                        count: '$due',
                        style: quiet,
                      ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                  ProgressCounter(
                    decks: DeckSelection(deck),
                    builder: (context, progress) => Text(
                      [
                        if (progress != null)
                          l10n.deckMasteredShort(progress.mastered),
                        ?publicationLabel(l10n, visibility),
                      ].join(' · '),
                      style: quiet,
                    ),
                  ),
                  if (publicationWhy(l10n, visibility) case final why?)
                    SizedBox(
                      width: double.infinity,
                      child: Text(why, style: quiet),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "볼 카드 n", its number in the accent.
class _Due extends StatelessWidget {
  const _Due({required this.count, required this.style});

  final String count;
  final TextStyle style;

  static const _mark = '\u{F0000}';

  @override
  Widget build(BuildContext context) {
    final [before, after] = AppLocalizations.of(context)
        .todayCount(_mark)
        .split(_mark);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: before),
          TextSpan(
            text: count,
            style: TextStyle(
              color: AppColors.of(context).accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(text: after),
        ],
      ),
    );
  }
}
