import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../design/app_text_field.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'cover.dart';
import 'cover_choices.dart';
import 'cover_tile.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'model.dart';
import 'providers.dart';

/// Asks for a new note's name in the 새 노트 sheet and makes the note,
/// returning it, or null when the sheet is dismissed. The cover over the name
/// is the one the note will get, which "표지 바꾸기" changes in the same sheet
/// (ADR 0337).
Future<Deck?> showNewDeckSheet(BuildContext context) =>
    showAppSheet<Deck>(context, builder: (_) => const NewDeckSheet());

class NewDeckSheet extends ConsumerStatefulWidget {
  const NewDeckSheet({super.key});

  @override
  ConsumerState<NewDeckSheet> createState() => _NewDeckSheetState();
}

class _NewDeckSheetState extends ConsumerState<NewDeckSheet> {
  /// How long the typing rests before the cover follows the name, so it does
  /// not change with every letter.
  static const _rest = Duration(milliseconds: 300);

  final _name = TextEditingController();
  Timer? _resting;

  /// The deck's id before it is made, so the cover shown is the one it gets.
  late final _id = ref.read(deckRepositoryProvider).newDeckId();

  /// The cover the name says, as of the last rest.
  late var _named = coverOf(id: _id, name: '');

  /// The cover chosen, which the name then no longer changes; null while none
  /// is.
  Cover? _chosen;
  var _choosing = false;
  var _busy = false;

  /// Why the deck was not made; null while it did not fail.
  String? _problem;

  String get _typed => _name.text.trim();

  @override
  void dispose() {
    _resting?.cancel();
    _name.dispose();
    super.dispose();
  }

  void _follow() {
    _resting?.cancel();
    setState(() => _named = coverOf(id: _id, name: _typed));
  }

  void _onTyped(String _) {
    _resting?.cancel();
    _resting = Timer(_rest, _follow);
  }

  void _choose() {
    _follow();
    setState(() => _choosing = true);
  }

  Future<void> _make() async {
    if (_typed.isEmpty || _busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final made = await ref
          .read(deckRepositoryProvider)
          .createDeck(_typed, id: _id, cover: _chosen);
      if (mounted) Navigator.of(context).pop(made);
    } on DeckFailure catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = describeFailure(l10n, failure);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    void back() => setState(() => _choosing = false);
    // Back from the covers leads to the name, which is still typed there.
    return PopScope(
      canPop: !_choosing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back();
      },
      child: _choosing
          ? AppSheet(
              title: l10n.changeCover,
              body: l10n.coversPaintAsLearned,
              onClose: back,
              content: CoverChoices(
                selected: _chosen ?? _named,
                onChosen: (cover) => setState(() {
                  _chosen = cover;
                  _choosing = false;
                }),
              ),
            )
          : AppSheet(
              title: l10n.newDeck,
              onClose: () => Navigator.of(context).pop(),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.s12,
                children: [
                  Center(
                    child: Semantics(
                      button: true,
                      label: l10n.changeCover,
                      excludeSemantics: true,
                      onTap: _choose,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.cover),
                        onTap: _choose,
                        child: Column(
                          spacing: AppSpace.s8,
                          children: [
                            CoverTile(
                              cover: _chosen ?? _named,
                              painted: 0,
                              size: AppSize.coverPreview,
                            ),
                            Text(
                              l10n.changeCover,
                              style: AppType.caption.copyWith(
                                color: colors.accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  MergeSemantics(
                    child: Semantics(
                      label: l10n.deckName,
                      child: AppTextField(
                        hint: l10n.deckName,
                        controller: _name,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        onChanged: _onTyped,
                        onSubmitted: (_) => _make(),
                      ),
                    ),
                  ),
                  if (_problem case final problem?)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        problem,
                        style: AppType.caption.copyWith(
                          color: colors.dontKnowText,
                        ),
                      ),
                    ),
                ],
              ),
              actions: [
                ListenableBuilder(
                  listenable: _name,
                  builder: (context, _) => AppButton(
                    label: l10n.makeDeck,
                    size: AppButtonSize.cta,
                    onPressed: _typed.isEmpty || _busy ? null : _make,
                  ),
                ),
              ],
            ),
    );
  }
}
