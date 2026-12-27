import 'package:flutter/material.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/bottom_actions.dart';
import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_menu.dart';
import '../../design/app_sheet.dart';
import '../../design/raised_icon_button.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'choices.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'list_message.dart';
import 'copy_sheet.dart';
import 'model.dart';
import 'sharing_service.dart';
import '../../design/word_break.dart';

/// A public deck's name, owner, description, counts and first cards, with
/// the action that copies it and a menu that reports it or blocks its owner.
/// Pops with true once the owner is blocked.
class PublicDeckScreen extends StatefulWidget {
  const PublicDeckScreen({
    super.key,
    required this.sharing,
    required this.deck,
  });

  final SharingService sharing;
  final PublicDeckSummary deck;

  @override
  State<PublicDeckScreen> createState() => _PublicDeckScreenState();
}

class _PublicDeckScreenState extends State<PublicDeckScreen> {
  late Future<List<PublicCard>> _cards = widget.sharing.preview(widget.deck.id);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final deck = widget.deck;
    final description = deck.description;
    final deckLine = l10n.publicDeckLine(
      deck.ownerName.value,
      deck.cardCount,
      deck.copyCount,
    );
    return ScreenSkeleton(
      title: deck.name,
      userTitle: true,
      actions: AppMenu(
        items: [
          MenuItemButton(onPressed: _report, child: Text(l10n.reportDeck)),
          MenuItemButton(onPressed: _block, child: Text(l10n.blockUser)),
        ],
        builder: (context, controller, _) => RaisedIconButton(
          tooltip: l10n.deckActions,
          icon: AppGlyph.more,
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
        ),
      ),
      body: [
        SliverList.list(
          children: [
            Text(
              keepWords(deckLine),
              semanticsLabel: deckLine,
              style: AppType.secondary.copyWith(color: colors.muted),
            ),
            if (description != null && description.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              Text(
                keepWords(description),
                semanticsLabel: description,
                style: AppType.body,
              ),
            ],
            const SizedBox(height: AppSpace.s24),
            FutureBuilder(
              future: _cards,
              builder: (context, snapshot) => switch (snapshot) {
                AsyncSnapshot(hasData: true, :final data?) when data.isEmpty =>
                  ListMessage(l10n.noCards),
                AsyncSnapshot(hasData: true, :final data?) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppGroup(
                      children: [
                        for (final card in data)
                          CardBackRow(
                            front: card.front,
                            back: card.back,
                            cells: card.cells,
                          ),
                      ],
                    ),
                    if (deck.cardCount > data.length)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.s8),
                        child: Text(
                          l10n.previewFirstCards(data.length, deck.cardCount),
                          textAlign: TextAlign.center,
                          style: AppType.caption.copyWith(color: colors.muted),
                        ),
                      ),
                  ],
                ),
                AsyncSnapshot(:final error?, :final stackTrace) => ListMessage(
                  switch (error) {
                    SharingFailure() => describeSharingFailure(l10n, error),
                    _ => Error.throwWithStackTrace(
                      error,
                      stackTrace ?? StackTrace.current,
                    ),
                  },
                  onRetry: () => setState(() {
                    // Shown by the builder, which subscribes a frame later.
                    _cards = widget.sharing.preview(widget.deck.id)..ignore();
                  }),
                ),
                _ => Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s40),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: l10n.loading,
                    ),
                  ),
                ),
              },
            ),
          ],
        ),
      ],
      bottom: BottomActions(
        secondary: AppButton(
          label: l10n.copyToMyDecks,
          size: AppButtonSize.cta,
          onPressed: _copy,
        ),
      ),
    );
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await showCopySheet(
      context,
      sharing: widget.sharing,
      deck: widget.deck,
    );
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _report() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final reason = await showAppSheet<ReportReason>(
      context,
      builder: (_) => const _ReportSheet(),
    );
    if (reason == null) return;
    final message = await describing(l10n, () async {
      return switch (await widget.sharing.report(widget.deck.id, reason)) {
        ReportOutcome.reported => l10n.reported,
        ReportOutcome.alreadyReported => l10n.alreadyReported,
      };
    });
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _block() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final name = widget.deck.ownerName.value;
    final confirmed = await showAppConfirm(
      context,
      title: l10n.blockTitle(name),
      titleWritten: true,
      consequence: l10n.blockBody,
      confirmLabel: l10n.block,
    );
    if (!confirmed) return;
    var blocked = false;
    final message = await describing(l10n, () async {
      await widget.sharing.block(widget.deck.owner);
      blocked = true;
      return l10n.blocked(name);
    });
    messenger.showSnackBar(SnackBar(content: Text(message)));
    if (blocked) navigator.pop(true);
  }
}

/// Asks why the deck is reported; pops with the reason, or nothing when
/// dismissed.
class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  ReportReason? _reason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reason = _reason;
    return AppSheet(
      title: l10n.reportTitle,
      content: ChoiceRows<ReportReason>(
        choices: [
          (title: l10n.reportInappropriate, value: ReportReason.inappropriate),
          (title: l10n.reportSexual, value: ReportReason.sexual),
          (title: l10n.reportSpam, value: ReportReason.spam),
          (title: l10n.reportCopyright, value: ReportReason.copyright),
          (title: l10n.reportOther, value: ReportReason.other),
        ],
        chosen: reason,
        onChosen: (value) => setState(() => _reason = value),
      ),
      actions: [
        AppButton(
          label: l10n.reportConfirm,
          size: AppButtonSize.cta,
          onPressed: reason == null
              ? null
              : () => Navigator.of(context).pop(reason),
        ),
      ],
    );
  }
}
