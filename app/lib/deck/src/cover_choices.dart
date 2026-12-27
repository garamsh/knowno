import 'package:flutter/material.dart';

import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'cover.dart';
import 'cover_tile.dart';

/// The covers a note can have, four to a row and painted whole, as 새 노트
/// and 노트 꾸미기 offer them in a sheet: [selected], where one is, ringed,
/// and a tap handing its cover to [onChosen].
class CoverChoices extends StatelessWidget {
  const CoverChoices({
    super.key,
    required this.selected,
    required this.onChosen,
  });

  static const _columns = 4;

  final Cover? selected;

  /// Null while the caller stores the choice.
  final ValueChanged<Cover>? onChosen;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: _columns,
    // A row as high as a cover in its ring, whatever the sheet's width.
    childAspectRatio: 1,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    children: [
      for (final cover in Cover.values)
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _Option(
              cover: cover,
              selected: cover == selected,
              onTap: switch (onChosen) {
                final onChosen? => () => onChosen(cover),
                null => null,
              },
            ),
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

  /// The ring's width, and the gap between it and the cover.
  static const _ring = 3.0;

  final Cover cover;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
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
              // The sheet's own colour while it rings nothing.
              color: selected ? colors.accent : colors.ground,
              width: _ring,
            ),
          ),
          child: CoverTile(cover: cover, painted: 1, size: AppSize.coverChoice),
        ),
      ),
    );
  }
}
