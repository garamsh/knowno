import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../design/mascot_dialog.dart';
import 'photo_imports.dart';

/// Says over [context] that the plan stops what was just pressed, as [said],
/// with the way to [offer], a plan that does not, where one is made. Resolves
/// to whether that was opened, and then with what the plan lets through read
/// again.
Future<bool> showLimit(
  BuildContext context,
  PhotoImports imports,
  ({String title, String? line}) said, {
  required Future<void> Function(BuildContext)? offer,
}) async {
  final learns = await showMascotDialog(
    context,
    title: said.title,
    line: said.line,
    action: offer == null ? null : AppLocalizations.of(context).planLearnPlus,
  );
  if (!learns || offer == null || !context.mounted) return false;
  await offer(context);
  await imports.readLeft();
  return true;
}
