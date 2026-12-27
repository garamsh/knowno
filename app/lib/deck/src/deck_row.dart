import 'package:flutter/material.dart';

import '../../design/app_chip.dart';
import '../../design/app_list_row.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../media/media.dart';
import 'cover.dart';
import 'cover_tile.dart';
import 'model.dart';

/// A deck on a row: its cover, [painted] so far, its name with "공개" when it
/// is published and [today] beside them, and [progress] under them, or its
/// card count while [progress] is null. A tap calls [onOpen].
class DeckRow extends StatelessWidget {
  const DeckRow({
    super.key,
    required this.deck,
    required this.cardCount,
    required this.onOpen,
    this.painted = 0,
    this.paintedFrom,
    this.today,
    this.progress,
  });

  final Deck deck;
  final int cardCount;

  /// Opens the deck.
  final VoidCallback onOpen;

  /// How much of the cover is painted, from 0 to 1, and the smaller share it
  /// spreads from, if it is to spread ([CoverTile.from]).
  final double painted;
  final double? paintedFrom;

  /// What the deck holds for today, as its caller draws it.
  final Widget? today;

  /// How far the deck's cards have come, as its caller draws it.
  final Widget? progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: AppRowSurface(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s12,
            AppSpace.s12,
            AppSpace.s16,
            AppSpace.s12,
          ),
          child: Row(
            spacing: AppSpace.s12,
            children: [
              NoteCover.of(deck, painted: painted, from: paintedFrom),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpace.s4,
                  children: [
                    // What stands beside the name goes under it where the two
                    // do not fit on one line.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpace.s8,
                      children: [
                        Text(
                          keepWords(deck.name),
                          semanticsLabel: deck.name,
                          style: AppType.bodyStrong,
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: AppSpace.s8,
                          children: [
                            if (publicationLabel(l10n, deck.visibility)
                                case final label?)
                              AppChip(label: label),
                            ?today,
                          ],
                        ),
                      ],
                    ),
                    progress ??
                        Text(
                          l10n.cardCount(cardCount),
                          style: AppType.caption.copyWith(color: colors.muted),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover of a note, [size] across: its photo, where it holds one of
/// before the covers, or else [cover] with [painted] of it in colour, spread
/// from [from] as [CoverTile] spreads it. A photo not yet on the device shows
/// the cover until it is. Hidden from screen readers, beside the name.
class NoteCover extends StatelessWidget {
  const NoteCover({
    super.key,
    required this.cover,
    required this.painted,
    this.photo,
    this.from,
    this.size = AppSize.cover,
  });

  /// [deck]'s.
  NoteCover.of(
    Deck deck, {
    super.key,
    required this.painted,
    this.from,
    this.size = AppSize.cover,
  }) : cover = coverOf(id: deck.id, name: deck.name, icon: deck.icon),
       photo = deck.image;

  final Cover cover;
  final double painted;
  final MediaId? photo;
  final double? from;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tile = CoverTile(
      cover: cover,
      painted: painted,
      from: from,
      size: size,
    );
    final photo = this.photo;
    if (photo == null) return tile;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.cover),
        child: SizedBox.square(
          dimension: size,
          child: MediaImage(photo, fallback: tile),
        ),
      ),
    );
  }
}

/// The chip for where the server has a note; null for a private one.
String? publicationLabel(AppLocalizations l10n, DeckVisibility visibility) =>
    switch (visibility) {
      PublicDeck() => l10n.publicChip,
      CheckingDeck() => l10n.publicationChecking,
      HeldDeck() => l10n.publicationHeld,
      RefusedDeck() => l10n.publicationRefused,
      PrivateDeck() => null,
    };

/// The one sentence of why a note is not public; null while it is, or
/// private by its owner's choice.
String? publicationWhy(AppLocalizations l10n, DeckVisibility visibility) =>
    switch (visibility) {
      CheckingDeck() => l10n.publicationCheckingWhy,
      HeldDeck() => l10n.publicationHeldWhy,
      RefusedDeck() => l10n.publicationRefusedWhy,
      PublicDeck() || PrivateDeck() => null,
    };
