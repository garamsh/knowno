import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'cover.dart';
import 'cover_choices.dart';
import 'deck_row.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'model.dart';
import 'providers.dart';

/// Asks for [deck]'s cover in the 노트 꾸미기 sheet, which holds the covers 새
/// 노트 offers. The one tapped is stored and closes the sheet; a dismissal
/// stores nothing. A note with a photo of before the covers shows it over
/// them, and the cover chosen takes its place.
Future<void> showDeckAppearanceSheet(
  BuildContext context, {
  required Deck deck,
}) => showAppSheet<void>(context, builder: (_) => _AppearanceSheet(deck: deck));

class _AppearanceSheet extends ConsumerStatefulWidget {
  const _AppearanceSheet({required this.deck});

  final Deck deck;

  @override
  ConsumerState<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends ConsumerState<_AppearanceSheet> {
  /// While the choice is stored.
  var _busy = false;

  /// Why storing the choice failed; null while it did not.
  String? _problem;

  Future<void> _store(Cover cover) async {
    final l10n = AppLocalizations.of(context);
    final deck = widget.deck;
    final decks = ref.read(deckRepositoryProvider);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await decks.setCover(deck.id, cover);
      if (deck.image != null) await decks.setImage(deck.id, null);
    } on DeckFailure catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = describeFailure(l10n, failure);
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deck = widget.deck;
    final photo = deck.image != null;
    return AppSheet(
      title: l10n.deckAppearance,
      body: photo ? l10n.coverReplacesPhoto : l10n.coversPaintAsLearned,
      onClose: () => Navigator.of(context).pop(),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s12,
        children: [
          if (photo)
            Center(
              child: NoteCover.of(deck, painted: 1, size: AppSize.coverPreview),
            ),
          if (_problem case final problem?)
            Semantics(
              liveRegion: true,
              child: Text(
                problem,
                style: AppType.caption.copyWith(
                  color: AppColors.of(context).dontKnowText,
                ),
              ),
            ),
          CoverChoices(
            selected: photo
                ? null
                : coverOf(id: deck.id, name: deck.name, icon: deck.icon),
            onChosen: _busy ? null : _store,
          ),
        ],
      ),
    );
  }
}
