import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_button.dart';
import 'mascot.dart';
import 'theme.dart';
import 'word_break.dart';

/// A screen's body with nothing to show (ADR 0348): [title], one sentence of
/// what is missing, [line] under it where one more helps, and the one [action]
/// to take next, in the middle of what the screen has left.
///
/// Where the user has made nothing yet, [first], the thinking mascot stands
/// over it and the action is the screen's primary. A search that finds nothing
/// draws no mascot, and its action is a secondary button, as the retry of a
/// failed read is. A photo that failed is the [picture], and its actions, at
/// the screen's foot, leave [action] null. Both say so as they come.
class SliverEmptyState extends StatelessWidget {
  const SliverEmptyState({
    super.key,
    required this.title,
    this.line,
    this.picture,
    this.action,
    this.first = false,
  });

  final String title;
  final String? line;
  final Widget? picture;
  final ({String label, VoidCallback onPressed})? action;
  final bool first;

  static const _mascotSize = 132.0;

  /// The room under the picture, under the title and over the button.
  static const _underPicture = 18.0;
  static const _underTitle = 6.0;
  static const _overAction = 22.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final line = this.line;
    final action = this.action;
    final picture = first
        ? const Mascot(expression: MascotExpression.thinking, size: _mascotSize)
        : this.picture;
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
                if (picture != null) ...[
                  picture,
                  const SizedBox(height: _underPicture),
                ],
                Semantics(
                  header: true,
                  liveRegion: !first,
                  child: Text(
                    keepWords(title),
                    semanticsLabel: title,
                    textAlign: TextAlign.center,
                    style: AppType.deckTitle.copyWith(color: colors.ink),
                  ),
                ),
                if (line != null) ...[
                  const SizedBox(height: _underTitle),
                  Semantics(
                    liveRegion: !first,
                    child: _Line(
                      line,
                      style: AppType.body.copyWith(color: colors.muted),
                    ),
                  ),
                ],
                if (action != null) ...[
                  const SizedBox(height: _overAction),
                  AppButton(
                    label: action.label,
                    variant: first
                        ? AppButtonVariant.primary
                        : AppButtonVariant.secondary,
                    onPressed: action.onPressed,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [text] centred. A line of it that holds [clauseBreak] and does not fit
/// breaks there first, each side wrapping on its own only if it still does not.
class _Line extends StatelessWidget {
  const _Line(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    Widget said(String words, {String? label}) => Text(
      keepWords(words),
      semanticsLabel: label,
      textAlign: TextAlign.center,
      style: style,
    );
    if (!text.contains(clauseBreak)) return said(text, label: text);
    return Semantics(
      label: text.replaceAll(clauseBreak, ''),
      excludeSemantics: true,
      child: Column(
        children: [
          for (final line in text.split('\n'))
            Wrap(
              alignment: WrapAlignment.center,
              // The space stays with the clause before it, to part the two.
              children: line
                  .replaceAll('$clauseBreak ', '\u00a0\n')
                  .split('\n')
                  .map(said)
                  .toList(),
            ),
        ],
      ),
    );
  }
}
