import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import 'open_assistant.dart';

/// 학습's "말랑이와 지난 대화", which opens the conversation the device keeps.
/// The screen leaves it out where the device keeps none.
class PastConversationRow extends StatelessWidget {
  const PastConversationRow({super.key});

  @override
  Widget build(BuildContext context) => SettingsRow(
    title: AppLocalizations.of(context).settingsPastConversation,
    trailing: const SettingsChevron(),
    onTap: () => unawaited(openAssistant(context)),
  );
}
