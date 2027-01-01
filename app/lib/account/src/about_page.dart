import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import 'legal.dart';
import 'providers.dart';

/// "앱 정보": the app's version, the terms and the privacy policy.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    Widget link(String title, Uri uri) => SettingsRow(
      title: title,
      trailing: const SettingsChevron(),
      onTap: () => openLegalLink(context, ref, uri),
    );
    return SettingsPage(
      title: l10n.aboutTitle,
      children: [
        SettingsGroup(
          children: [
            SettingsRow(
              title: l10n.aboutVersion,
              value: ref.watch(appVersionProvider),
            ),
            link(l10n.termsOfService, termsOfServiceUrl),
            link(l10n.privacyPolicy, privacyPolicyUrl),
          ],
        ),
      ],
    );
  }
}
