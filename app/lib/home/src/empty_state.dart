import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/mascot.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';

/// A `ScreenSkeleton`'s body with nothing to list (ADR 0348): [title], one
/// sentence of what is missing, [line] under it where one more helps, and the
/// one [action] to take next, in the middle of what the screen has left.
///
/// Where the user has made nothing yet, [first], the thinking mascot stands
/// over it and the action is the screen's primary. A search that finds nothing
/// draws no mascot, and its action is a secondary button.
class SliverEmptyState extends StatelessWidget {
  const SliverEmptyState({
    super.key,
    required this.title,
    this.line,
    required this.action,
    this.first = false,
  });

  final String title;
  final String? line;
  final ({String label, VoidCallback onPressed}) action;
  final bool first;

  static const _mascotSize = 132.0;

  /// The room under the mascot, under the title and over the button.
  static const _underMascot = 18.0;
  static const _underTitle = 6.0;
  static const _overAction = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final line = this.line;
    return SliverLayoutBuilder(
      builder: (context, constraints) => SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            // Less the skeleton's own room at its foot.
            minHeight: math.max(
              0,
              constraints.viewportMainAxisExtent -
                  constraints.precedingScrollExtent -
                  AppSpace.s24,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s4,
              vertical: AppSpace.s40,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (first) ...[
                  const Mascot(
                    expression: MascotExpression.thinking,
                    size: _mascotSize,
                  ),
                  const SizedBox(height: _underMascot),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    keepWords(title),
                    semanticsLabel: title,
                    textAlign: TextAlign.center,
                    style: AppType.title.copyWith(color: colors.ink),
                  ),
                ),
                if (line != null) ...[
                  const SizedBox(height: _underTitle),
                  Text(
                    keepWords(line),
                    semanticsLabel: line,
                    textAlign: TextAlign.center,
                    style: AppType.body.copyWith(color: colors.muted),
                  ),
                ],
                const SizedBox(height: _overAction),
                AppButton(
                  label: action.label,
                  variant: first
                      ? AppButtonVariant.primary
                      : AppButtonVariant.secondary,
                  onPressed: action.onPressed,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
