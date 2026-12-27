import 'dart:math';

import 'package:flutter/material.dart';

import '../../design/theme.dart';

/// Cards on one rounded bar, parted by how far they are learned: the mastered
/// in the accent, the learning in `progressLearning` and the new in
/// `progressNew`, which is also the empty bar's colour, a gap between the
/// parts. A part with a card is never narrower than [minPart]. Read as
/// [semanticsLabel], which states the three counts, since the light parts
/// alone tell no one (ADR 0318).
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.mastered,
    required this.learning,
    required this.fresh,
    required this.semanticsLabel,
    this.height = AppSpace.s8 + 2,
  });

  final int mastered;
  final int learning;
  final int fresh;
  final String semanticsLabel;
  final double height;

  /// The narrowest a part is drawn, so that one card among thousands shows.
  static const minPart = 4.0;
  static const _gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final parts = [
      (mastered, colors.accent),
      (learning, colors.progressLearning),
      (fresh, colors.progressNew),
    ].where((part) => part.$1 > 0).toList();
    return Semantics(
      container: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: parts.isEmpty
              ? ColoredBox(color: colors.progressNew)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final widths = _widths([
                      for (final (count, _) in parts) count,
                    ], constraints.maxWidth - _gap * (parts.length - 1));
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: _gap,
                      children: [
                        for (final (index, (_, color)) in parts.indexed)
                          SizedBox(
                            width: widths[index],
                            child: ColoredBox(color: color),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  /// [space] shared by [counts], each at least [minPart]: what the small parts
  /// are widened by comes out of the widest.
  static List<double> _widths(List<int> counts, double space) {
    final total = counts.fold(0, (sum, count) => sum + count);
    final widths = [
      for (final count in counts) max(minPart, space * count / total),
    ];
    final widest = widths.indexOf(widths.reduce(max));
    widths[widest] -= widths.fold(0.0, (sum, width) => sum + width) - space;
    return widths;
  }
}
