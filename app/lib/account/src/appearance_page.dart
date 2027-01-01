import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_icon.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../design/theme_choice.dart';
import '../../l10n/app_localizations.dart';

/// The name a user reads for [mode].
String themeName(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
  ThemeMode.system => l10n.themeSystem,
  ThemeMode.light => l10n.themeLight,
  ThemeMode.dark => l10n.themeDark,
};

/// "화면": the theme, following the system, light or dark, applied at once.
class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(themeModeProvider);
    return SettingsPage(
      title: l10n.displaySection,
      children: [
        SettingsGroup(
          header: l10n.themeTitle,
          children: [
            for (final mode in [
              ThemeMode.system,
              ThemeMode.light,
              ThemeMode.dark,
            ])
              SettingsRow(
                title: themeName(l10n, mode),
                selected: mode == current,
                // The page's theme, under this context's, holds the accent.
                trailing: mode == current
                    ? Builder(
                        builder: (context) => AppIcon(
                          AppGlyph.check,
                          color: AppColors.of(context).accent,
                        ),
                      )
                    : null,
                onTap: () => ref.read(themeModeProvider.notifier).choose(mode),
              ),
          ],
        ),
      ],
    );
  }
}
