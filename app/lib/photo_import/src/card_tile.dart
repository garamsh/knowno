import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../deck/deck.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'import_list.dart';

/// The front's share of a card whose sides stand side by side.
const _frontShare = 0.42;

/// The fewest syllables a front's line must have room for beside its answer:
/// a Korean word and its particle, which would break inside the word in less.
const _frontSyllables = 5;

/// How the cards of a list are drawn, every one the same way: whether their
/// sides stand side by side, and the syllables a line of each has room for.
typedef CardLayout = ({bool sideBySide, int front, int back});

/// The layout of the cards of a list [width] wide at the text size of
/// [context], whatever the length of their text: only a text size that leaves
/// a front room for a few characters stacks the sides.
CardLayout cardLayoutOf(BuildContext context, double width) {
  final painter = TextPainter(
    text: const TextSpan(text: '가', style: AppType.bodyStrong),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final syllable = painter.width;
  painter.dispose();
  final inner = width - 2 * AppSpace.s16;
  final front = (inner * _frontShare - AppSpace.s8) ~/ syllable;
  if (front < _frontSyllables) {
    final whole = inner ~/ syllable;
    return (sideBySide: false, front: whole, back: whole);
  }
  return (
    sideBySide: true,
    front: front,
    back: (inner * (1 - _frontShare) - AppSpace.s16) ~/ syllable,
  );
}

/// The way each piece of [side]'s text breaks into lines of [room] syllables:
/// between words, and with no short word alone on a line's end. A piece that
/// ends inside a line, before a bold word say, is no line's end.
String Function(String) _lineBreaks(List<Content> side, int room) {
  final whole = '${plainText(side)}\n';
  return (piece) => whole.contains('${piece.split('\n').last}\n')
      ? keepLastWords(piece, room: room)
      : keepWords(piece);
}

/// One made card: its front, a line and its answer side by side, the line at
/// one place in every card, or, stacked at the largest text sizes, the answer
/// under the front; or a table or cloze card whole. One just
/// changed is on the tint; one left out has no fill and says why, with the way
/// back in. A tap opens it, and a swipe left leaves it out.
class CardTile extends StatelessWidget {
  const CardTile({
    super.key,
    required this.sides,
    required this.wholeFront,
    required this.layout,
    required this.included,
    required this.inDeck,
    required this.changed,
    required this.onInclude,
    required this.onEdit,
  });

  final CardSides sides;

  /// A table or cloze card's front, drawn whole in place of [sides].
  final List<Content>? wholeFront;
  final CardLayout layout;
  final bool included;

  /// Whether the note holds the card already.
  final bool inDeck;

  /// Whether the last refinement made or changed it.
  final bool changed;

  /// Includes the card or leaves it out; null while it has nothing to save.
  final ValueChanged<bool>? onInclude;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final onInclude = this.onInclude;
    final putBack = !included && onInclude != null;
    final wholeFront = this.wholeFront;
    final ink = included ? colors.ink : colors.muted;
    final front = AppType.bodyStrong.copyWith(color: ink);
    final back = AppType.body.copyWith(color: ink);
    final line = changed && included ? colors.lineOnTint : colors.line;
    final state = switch ((included, inDeck)) {
      (_, true) => l10n.importInDeck,
      (false, false) => l10n.importLeftOut,
      (true, false) => null,
    };
    final Widget card;
    if (wholeFront != null) {
      card = WholeCardView(wholeFront, revealed: true, style: front);
    } else {
      final frontText = Text.rich(
        contentSpan(
          l10n,
          sides.front,
          wrap: _lineBreaks(sides.front, layout.front),
        ),
        style: front,
      );
      final backText = Text.rich(
        contentSpan(
          l10n,
          sides.back,
          wrap: _lineBreaks(sides.back, layout.back),
        ),
        style: back,
      );
      card = layout.sideBySide
          ? _SideBySide(front: frontText, back: backText, line: line)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.s8,
              children: [frontText, backText],
            );
    }
    final spokenFront = wholeFront == null
        ? describeContent(l10n, sides.front)
        : spokenContent(l10n, wholeFront, revealed: false);
    final spoken = wholeFront == null
        ? '$spokenFront, ${describeContent(l10n, sides.back)}'
        : spokenContent(l10n, wholeFront, revealed: true);
    final tile = Material(
      color: switch ((included, changed)) {
        (false, _) => colors.ground,
        (true, true) => colors.brandTint,
        (true, false) => colors.surface,
      },
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        side: included ? BorderSide.none : BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: onEdit != null,
            label: [
              spoken,
              ?state,
              if (changed) l10n.importChanged,
              if (onEdit != null) l10n.importEditHint,
            ].join('. '),
            excludeSemantics: true,
            onTap: onEdit,
            customSemanticsActions: {
              if (onInclude != null)
                CustomSemanticsAction(
                  label: included
                      ? l10n.importRemove
                      : l10n.importInclude(spokenFront),
                ): () =>
                    onInclude(!included),
            },
            child: InkWell(
              onTap: onEdit,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSize.cardRow),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s16,
                    vertical: AppSpace.s8,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    heightFactor: 1,
                    child: card,
                  ),
                ),
              ),
            ),
          ),
          if (state != null)
            Padding(
              padding: const EdgeInsets.only(left: AppSpace.s16),
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      // As tall as the button beside it, so both stand on one
                      // line; alone, only the space under it.
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: putBack ? AppSpace.s12 : 0,
                          bottom: AppSpace.s12,
                        ),
                        child: Text(
                          keepWords(state),
                          style: AppType.note.copyWith(color: colors.muted),
                        ),
                      ),
                    ),
                  ),
                  if (putBack)
                    _PutBack(
                      label: l10n.importPutBack,
                      spoken: l10n.importInclude(spokenFront),
                      onTap: () => onInclude(true),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: Dismissible(
          key: key ?? UniqueKey(),
          direction: included && onInclude != null
              ? DismissDirection.endToStart
              : DismissDirection.none,
          confirmDismiss: (_) async {
            onInclude?.call(false);
            return false;
          },
          background: ColoredBox(
            color: colors.dontKnowText,
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpace.gutter),
                child: Text(
                  l10n.importRemove,
                  style: AppType.label.copyWith(color: colors.onDontKnowText),
                ),
              ),
            ),
          ),
          child: tile,
        ),
      ),
    );
  }
}

/// A front and its answer, the shorter in the middle of the taller, with a line between them as tall as the
/// card. The line is drawn in what the taller side takes, so a card is laid out
/// once.
class _SideBySide extends StatelessWidget {
  const _SideBySide({
    required this.front,
    required this.back,
    required this.line,
  });

  final Widget front;
  final Widget back;
  final Color line;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(
      minHeight: AppSize.cardRow - 2 * AppSpace.s8,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final at = constraints.maxWidth * _frontShare;
        return Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            Row(
              children: [
                SizedBox(
                  width: at,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpace.s8),
                    child: front,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s16),
                    child: back,
                  ),
                ),
              ],
            ),
            Positioned(
              left: at,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: line),
            ),
          ],
        );
      },
    ),
  );
}

/// The way back into the list of a card left out.
class _PutBack extends StatelessWidget {
  const _PutBack({
    required this.label,
    required this.spoken,
    required this.onTap,
  });

  final String label;
  final String spoken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: spoken,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSize.tapTarget + AppSpace.s4,
          minHeight: AppSize.tapTarget + AppSpace.s4,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: AppSpace.s12,
          ),
          child: Text(
            label,
            style: AppType.note.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.of(context).accent,
            ),
          ),
        ),
      ),
    ),
  );
}
