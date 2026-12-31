import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'theme.dart';

/// A header's button of [icon] alone, on the raised surface over its edge,
/// named by [tooltip].
class RaisedIconButton extends StatelessWidget {
  const RaisedIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final AppGlyph icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.field);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppShadow.edge(colors.edge, AppSize.edgeRow),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: AppIcon(icon),
        style: IconButton.styleFrom(
          backgroundColor: colors.raised,
          foregroundColor: colors.ink,
          minimumSize: const Size.square(AppSize.headerButton),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
    );
  }
}
