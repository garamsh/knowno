import 'package:flutter/material.dart';

import '../../design/theme.dart';

/// [child], a list, fading out at its end into the ground.
class FadedEnd extends StatelessWidget {
  const FadedEnd({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ground = AppColors.of(context).ground;
    return Stack(
      children: [
        child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: AppSpace.s28,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [ground.withValues(alpha: 0), ground],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
