import 'package:flutter/material.dart';

import '../../design/app_icon.dart';
import '../../design/theme.dart';

/// [label], such as "원본 사진", in the list's top bar, which opens the photos;
/// faint while [onTap] is null.
class SourcePhotosLink extends StatelessWidget {
  const SourcePhotosLink({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppGlyph icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: AppSize.tapTarget + AppSpace.s4,
              // Room for the bar's other two buttons at any text size.
              maxWidth: MediaQuery.widthOf(context) - 3 * AppSize.tapTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
              child: Opacity(
                opacity: onTap == null ? AppFade.held : 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpace.s8,
                  children: [
                    AppIcon(icon, size: AppSpace.s20, color: colors.ink),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.note.copyWith(
                          color: colors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
