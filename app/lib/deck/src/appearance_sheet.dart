import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'cover.dart';
import 'deck_appearance.dart';
import 'deck_row.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'model.dart';
import 'providers.dart';

/// Asks for [deck]'s cover in the 노트 꾸미기 sheet, previewed over the
/// choices. A note with a photo of before the covers shows it, and "사진
/// 삭제", which leads to them. "저장" stores what changed and closes the
/// sheet; a dismissal stores nothing.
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
  late var _photo = widget.deck.image;

  /// The cover chosen here; null while none is, which keeps the deck's own.
  Cover? _chosen;

  /// While the choice is stored.
  var _busy = false;

  /// Why storing the choice failed; null while it did not.
  String? _problem;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final deck = widget.deck;
    final decks = ref.read(deckRepositoryProvider);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      if (_chosen case final cover?) await decks.setCover(deck.id, cover);
      if (_photo != deck.image) await decks.setImage(deck.id, _photo);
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
    final cover =
        _chosen ?? coverOf(id: deck.id, name: deck.name, icon: deck.icon);
    return AppSheet(
      title: l10n.deckAppearance,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s12,
        children: [
          Center(
            child: NoteCover(
              cover: cover,
              painted: 1,
              photo: _photo,
              size: AppSize.cover * 2,
            ),
          ),
          if (_photo != null)
            AppearanceGroup(
              label: l10n.deckAppearanceImage,
              child: AppButton(
                label: l10n.deckImageRemove,
                variant: AppButtonVariant.secondary,
                onPressed: _busy ? null : () => setState(() => _photo = null),
              ),
            )
          else
            CoverChoices(
              selected: cover,
              onChanged: _busy
                  ? null
                  : (cover) => setState(() => _chosen = cover),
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
        ],
      ),
      actions: [
        AppButton(
          label: l10n.save,
          size: AppButtonSize.cta,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}
