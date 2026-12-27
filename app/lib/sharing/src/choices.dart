import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/theme.dart';

/// One option of [Segments] or [ChoiceRows]: its [title] and the [value] it
/// stands for.
typedef Choice<T> = ({String title, T value});

/// Two or three [choices] that switch what stands under them at once: one
/// control on its edge, the [chosen] one on the primary fill, as 기록's
/// period (ADR 0349). A null [onChosen] disables them, and a choice outside
/// [enabled] is disabled alone.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.choices,
    required this.chosen,
    required this.onChosen,
    this.enabled,
  });

  final List<Choice<T>> choices;
  final T chosen;
  final ValueChanged<T>? onChosen;
  final Set<T>? enabled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.field),
        boxShadow: AppShadow.edge(colors.edge, AppSize.edgeRow),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.s4),
        // Each as high as the highest, where one takes two lines.
        child: IntrinsicHeight(
          child: Row(
            spacing: AppSpace.s4,
            children: [
              for (final (:title, :value) in choices)
                Expanded(child: _segment(colors, title, value)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segment(AppColors colors, String title, T value) {
    final on = value == chosen;
    final onChosen = enabled?.contains(value) ?? true ? this.onChosen : null;
    final radius = BorderRadius.circular(AppRadius.chip);
    return Semantics(
      button: true,
      enabled: onChosen != null,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: on ? colors.primary : colors.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          splashFactory: NoSplash.splashFactory,
          onTap: onChosen == null ? null : () => onChosen(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: AppType.label.copyWith(
                  color: on
                      ? colors.onPrimary
                      : onChosen == null
                      ? colors.muted
                      : colors.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sheet's [choices], a row each with ✓ at the end of the [chosen] one,
/// which the sheet's own action then takes (ADR 0349).
class ChoiceRows<T> extends StatelessWidget {
  const ChoiceRows({
    super.key,
    required this.choices,
    required this.chosen,
    required this.onChosen,
    this.subtitleOf,
  });

  final List<Choice<T>> choices;
  final T? chosen;
  final ValueChanged<T> onChosen;

  /// What stands under a value's title, if anything does.
  final String Function(T value)? subtitleOf;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (:title, :value) in choices)
        AppListRow(
          title: title,
          subtitle: subtitleOf?.call(value),
          selected: value == chosen,
          trailing: value == chosen
              ? AppIcon(AppGlyph.check, color: AppColors.of(context).ink)
              : const SizedBox.shrink(),
          onTap: () => onChosen(value),
        ),
    ],
  );
}
