import 'dart:math';

import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../refinement/refinement.dart';
import 'failure_message.dart';
import 'import_job.dart';
import 'refine_message.dart';
import 'source_words.dart';

/// What stands over the made cards: the title, which counts them, or says what
/// a refinement, or reading a photo again, is doing, did, or why it did not;
/// the note they go into, with the way to stop or to take back beside it; and
/// the actions that refine them, while refining is open. While photos are still being read, how many are
/// stands in the actions' place.
class ListHeader extends StatelessWidget {
  const ListHeader({
    super.key,
    required this.job,
    required this.cards,
    required this.deck,
    required this.stays,
    required this.saving,
    required this.onDeck,
    required this.onAsk,
    required this.onMore,
    required this.onInWords,
  });

  final ImportJob job;
  final int cards;

  /// The chosen deck's name, or null for a new deck made on saving.
  final String? deck;

  /// Whether it stays in sight over the list. Scrolling with it, at a large
  /// text size, the way back goes under the note where it has no room beside.
  final bool stays;

  /// Whether the cards are being saved, when nothing here can be pressed.
  final bool saving;

  final VoidCallback onDeck;
  final ValueChanged<RefineAsk> onAsk;
  final VoidCallback onMore;
  final VoidCallback onInWords;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (title, more) = _said(l10n);
    final deckLine = _DeckLine(name: deck, onTap: saving ? null : onDeck);
    final actions = _wayBack(l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.s4),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            keepWords(title),
            semanticsLabel: [title, ...more].join('. '),
            style: AppType.title.copyWith(color: colors.ink),
          ),
        ),
        for (final line in more)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s4),
            child: ExcludeSemantics(
              child: Text(
                keepWords(line),
                style: AppType.note.copyWith(color: colors.ink),
              ),
            ),
          ),
        if (stays)
          Row(
            spacing: AppSpace.s16,
            children: [
              Expanded(child: deckLine),
              ...actions,
            ],
          )
        else ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.s16,
            children: [deckLine, ...actions],
          ),
          const SizedBox(height: AppSpace.s8),
        ],
        if (job.reading)
          _Reading(
            SourceWords.of(l10n, job.batch).readOf(job.read, job.batch.length),
          )
        else if (job.listed.any(job.canRefine))
          if (job.refineUsedUp)
            const _UsedUp()
          else
            _RefineActions(
              asked: job.refining?.ask,
              waits: job.changing || saving,
              cards: job.refinableRows.isNotEmpty,
              onAsk: onAsk,
              onMore: job.listed.any((photo) => photo.readShort)
                  ? null
                  : onMore,
              onInWords: onInWords,
            ),
        const SizedBox(height: AppSpace.s12),
      ],
    );
  }

  /// The title, and what is said under it.
  (String, List<String>) _said(AppLocalizations l10n) {
    // A list still growing says so.
    if (job.reading) return (l10n.importTitleSoFar(cards), const []);
    if (job.refining case final refining?) {
      return (describeRefining(l10n, refining.ask), const []);
    }
    final words = SourceWords.of(l10n, job.listed);
    if (job.rereading != null) return (words.rereading, const []);
    if (job.rereadFailure?.failure case final failure?) {
      return (describeRereadFailure(l10n, failure, pdf: job.pdf), const []);
    }
    final failure = job.refineUsedUp ? null : job.refineFailure;
    final lines = [
      if (job.lastRefinement case final last?) ...[
        ...describeRefinement(l10n, last),
        if (failure != null) ...describeRefineFailure(l10n, failure, last.ask),
      ],
    ];
    return switch ((lines, job.reread)) {
      ([final first, ...final more], _) => (first, more),
      (_, final reread?) => (l10n.rereadDone(reread.cards), const []),
      _ => (l10n.importTitleCards(cards), const []),
    };
  }

  /// The way to stop what is under way, and to try again or take back what is
  /// done.
  List<Widget> _wayBack(AppLocalizations l10n) {
    AppButton action(String label, VoidCallback onPressed, {AppGlyph? glyph}) =>
        AppButton(
          label: label,
          glyph: glyph,
          variant: AppButtonVariant.accentText,
          onPressed: saving ? null : onPressed,
        );
    if (job.reading) {
      // Those sent are read to their end.
      return [if (job.waiting) action(l10n.refineStop, job.dropWaiting)];
    }
    if (job.refining != null) {
      return [action(l10n.refineStop, job.stopRefining)];
    }
    if (job.rereading != null) {
      return [action(l10n.refineStop, job.stopRereading)];
    }
    final refined = job.refined;
    final failure = job.refineUsedUp ? null : job.refineFailure;
    return [
      if (job.rereadFailure case (:final photo, :final failure)
          when isRetryable(failure) && job.canReread(photo))
        action(l10n.retry, () => job.rereadPhoto(photo)),
      if (failure != null &&
          canAskAgain(failure) &&
          !identical(refined, job.lastRefinement))
        action(l10n.retry, job.retryRefinement),
      if (refined != null)
        action(l10n.undo, job.undoRefinement, glyph: AppGlyph.undo)
      else if (job.reread != null)
        action(l10n.undo, job.undoReread, glyph: AppGlyph.undo),
    ];
  }
}

/// "`name` 노트에 추가돼요", or "새 노트에 추가돼요" while no deck is chosen, which
/// opens the deck chooser; faint while [onTap] is null.
class _DeckLine extends StatelessWidget {
  const _DeckLine({required this.name, required this.onTap});

  /// The chosen deck's name, or null for a new deck made on saving.
  final String? name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final line = switch (name) {
      final name? => l10n.importDeck(name),
      null => l10n.importNewDeck(l10n.newDeck),
    };
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        hint: l10n.photoTargetTitle,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSize.tapTarget + AppSpace.s4,
            ),
            child: Opacity(
              opacity: onTap == null ? AppFade.held : 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpace.s4,
                children: [
                  Flexible(
                    child: Text(
                      keepWords(line),
                      semanticsLabel: line,
                      style: AppType.note.copyWith(color: colors.muted),
                    ),
                  ),
                  AppIcon(
                    AppGlyph.chevronDown,
                    size: AppSize.smallIcon,
                    color: colors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The actions that refine the cards, each as wide as the others: side by side
/// on one line where they fit, else two to a line, or one where a word of two
/// would break. [asked]'s turns while it is under way.
class _RefineActions extends StatelessWidget {
  const _RefineActions({
    required this.asked,
    required this.waits,
    required this.cards,
    required this.onAsk,
    required this.onMore,
    required this.onInWords,
  });

  final RefineAsk? asked;

  /// Whether the list waits for an answer, or is being saved, so that none can
  /// be pressed.
  final bool waits;

  /// Whether there is a card to refine.
  final bool cards;
  final ValueChanged<RefineAsk> onAsk;

  /// Null where no more is made of the list, which then offers none.
  final VoidCallback? onMore;
  final VoidCallback onInWords;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final asked = this.asked;
    final actions = [
      (
        l10n.refineShorter,
        asked is MakeShorter,
        cards ? () => onAsk(const MakeShorter()) : null,
      ),
      (
        l10n.refineSplit,
        asked is SplitUp,
        cards ? () => onAsk(const SplitUp()) : null,
      ),
      if (onMore case final more?) (l10n.refineMore, asked is MakeMore, more),
      (l10n.refineInWords, asked is InWords, cards ? onInWords : null),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        double each(int columns) =>
            (constraints.maxWidth - (columns - 1) * AppSpace.s8) / columns;
        double widest(Iterable<String> texts) => [
          AppSize.tapTarget + AppSpace.s4,
          for (final text in texts) _widthOf(context, text) + 2 * AppSpace.s8,
        ].reduce(max);
        final labels = [for (final (label, _, _) in actions) label];
        final columns = switch (null) {
          _ when widest(labels) <= each(actions.length) => actions.length,
          _
              when widest(labels.expand((label) => label.split(' '))) <=
                  each(2) =>
            2,
          _ => 1,
        };
        final width = each(columns);
        Widget button((String, bool, VoidCallback?) action) {
          final (label, working, onPressed) = action;
          // A button with no room for the mark beside its label turns the
          // mark in the label's place, so that nothing moves.
          final beside =
              _widthOf(context, label) +
                  AppSize.checkIcon +
                  AppSpace.s4 +
                  AppSpace.s8 <=
              width;
          return AppButton(
            label: label,
            variant: AppButtonVariant.flatTonal,
            working: working && beside,
            loading: working && !beside,
            dense: true,
            onPressed: waits ? null : onPressed,
          );
        }

        return Column(
          spacing: AppSpace.s8,
          children: [
            for (var first = 0; first < actions.length; first += columns)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.s8,
                  children: [
                    for (var at = first; at < first + columns; at++)
                      Expanded(
                        child: at < actions.length
                            ? button(actions[at])
                            : const SizedBox(),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  /// How wide [label] stands on its button.
  static double _widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: keepWords(label),
        style: AppType.note.copyWith(fontWeight: FontWeight.w600),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

/// How many photos are read, while the others are.
class _Reading extends StatelessWidget {
  const _Reading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.bar),
      child: Row(
        spacing: AppSpace.s12,
        children: [
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: AppSize.smallIcon,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.accent,
              ),
            ),
          ),
          Expanded(
            child: Text(
              keepWords(text),
              semanticsLabel: text,
              style: AppType.note.copyWith(color: colors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// In the actions' place once the cards can be refined no more.
class _UsedUp extends StatelessWidget {
  const _UsedUp();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadius.field),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (line, style) in [
              (
                l10n.refineUsedUp,
                AppType.note.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              (
                l10n.refineUsedUpBody,
                AppType.note.copyWith(color: colors.muted),
              ),
            ])
              Text(keepWords(line), semanticsLabel: line, style: style),
          ],
        ),
      ),
    );
  }
}
