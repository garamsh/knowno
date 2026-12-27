import 'package:flutter/material.dart';

import '../../design/app_section_label.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'cover.dart';
import 'cover_tile.dart';
import 'editor_group.dart';

/// The covers a note can have, as 노트 꾸미기 and 새 노트 offer them: every one
/// painted whole, [selected] ringed, a tap handing its cover to [onChanged].
class CoverChoices extends StatelessWidget {
  const CoverChoices({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Cover selected;

  /// Null while the caller stores the choice.
  final ValueChanged<Cover>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppearanceGroup(
      label: l10n.deckAppearanceCover,
      child: GridView.extent(
        // The widest a column gets: a cover in its ring, and a gap.
        maxCrossAxisExtent: AppSize.cover + 4 * _Option._ring + AppSpace.s8,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        mainAxisSpacing: AppSpace.s8,
        crossAxisSpacing: AppSpace.s8,
        children: [
          for (final cover in Cover.values)
            Center(
              child: _Option(
                cover: cover,
                selected: cover == selected,
                onTap: switch (onChanged) {
                  final onChanged? => () => onChanged(cover),
                  null => null,
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// One white group of a note's look, headed by [label].
class AppearanceGroup extends StatelessWidget {
  const AppearanceGroup({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => EditorGroup(
    children: [
      Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s12,
          children: [AppSectionLabel(label), child],
        ),
      ),
    ],
  );
}

/// One cover to choose, named for a screen reader and read as selected or
/// not, in a ring while [selected].
class _Option extends StatelessWidget {
  const _Option({
    required this.cover,
    required this.selected,
    required this.onTap,
  });

  /// The ring and the gap between it and the cover.
  static const _ring = 2.0;

  final Cover cover;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.cover + 2 * _ring);
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: AppLocalizations.of(context).coverName(cover.name),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(_ring),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? AppColors.of(context).accent
                  : AppColors.of(context).surface,
              width: _ring,
            ),
          ),
          child: CoverTile(cover: cover, painted: 1, size: AppSize.cover),
        ),
      ),
    );
  }
}
