import 'package:flutter/material.dart';

import 'theme.dart';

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

/// A front and its answer, the shorter in the middle of the taller, with a line between them as tall as the
/// card. The line is drawn in what the taller side takes, so a card is laid out
/// once.
class SideBySide extends StatelessWidget {
  const SideBySide({
    super.key,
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
