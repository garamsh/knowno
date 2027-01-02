import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';

/// 홈's button to the study time, "오늘의 목표" over the day's goal: a
/// small pill in the hero button's colours on its edge, a chevron after the
/// words, touched over a tap target taller than it: raised by [rise] within
/// that, it stands further from the words under it in a layout no taller.
class GoalChip extends StatelessWidget {
  const GoalChip({
    super.key,
    required this.label,
    required this.onPressed,
    this.rise = 0,
  });

  final String label;
  final VoidCallback onPressed;

  /// How far up the tap target the pill stands, from 0, its middle, to 1, its
  /// top.
  final double rise;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    const radius = BorderRadius.all(Radius.circular(AppRadius.panel));
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Align(
              alignment: Alignment(0, -rise),
              widthFactor: 1,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: AppShadow.edge(
                    colors.onHeroEdge,
                    AppSize.edgeCard,
                  ),
                ),
                child: Material(
                  color: colors.heroButton,
                  borderRadius: radius,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: onPressed,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.s16,
                        AppSpace.s4,
                        AppSpace.s12,
                        AppSpace.s4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpace.s4,
                        children: [
                          Flexible(
                            child: Text(
                              keepWords(label),
                              semanticsLabel: label,
                              style: AppType.label.copyWith(
                                color: colors.onHeroButton,
                              ),
                            ),
                          ),
                          AppIcon(
                            AppGlyph.chevronDown,
                            size: AppSize.checkIcon,
                            color: colors.onHeroButton,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
