import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_list_row.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'photo_source.dart';

/// Asks, under [title], whether to take a photo or to choose from the album;
/// null when the sheet is dismissed.
Future<PhotoOrigin?> showPhotoOrigins(
  BuildContext context, {
  required String title,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<PhotoOrigin>(
    context,
    builder: (context) => AppSheet(
      title: title,
      content: AppGroup(
        children: [
          for (final (origin, icon, label) in [
            (PhotoOrigin.camera, LucideIcons.camera, l10n.photoCamera),
            (PhotoOrigin.album, LucideIcons.image, l10n.photoAlbum),
          ])
            AppListRow(
              leading: Icon(icon, color: AppColors.of(context).ink2),
              title: label,
              onTap: () => Navigator.of(context).pop(origin),
            ),
        ],
      ),
    ),
  );
}
