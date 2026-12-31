import 'package:flutter/material.dart';

import '../../design/theme.dart';

/// [child] on [AppColors.hidden], rounded on [AppRadius.chip] and inset 12
/// by 8: how a card list's row marks a whole part study hides until the
/// reveal.
class HiddenBox extends StatelessWidget {
  const HiddenBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.of(context).hidden,
      borderRadius: BorderRadius.circular(AppRadius.chip),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s12,
        vertical: AppSpace.s8,
      ),
      child: child,
    ),
  );
}
