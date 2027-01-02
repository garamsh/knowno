import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';

/// 홈's button to the study time, "오늘의 목표" before the goal is reached: a
/// small pill in the hero button's colours on its edge, a chevron after the
/// words, touched over a tap target.
class GoalChip extends StatelessWidget {
  const GoalChip({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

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
            child: Center(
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
