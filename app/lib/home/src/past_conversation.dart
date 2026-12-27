import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../assistant/assistant.dart';
import '../../design/app_list_row.dart';
import '../../design/app_section_label.dart';
import '../../design/theme.dart';
import '../../l10n/app_localizations.dart';
import 'open_assistant.dart';

/// 설정's "말랑이": "지난 대화", which opens the conversation the device keeps.
/// Nothing where it keeps none.
class PastConversationGroup extends ConsumerWidget {
  const PastConversationGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(pastConversationProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionLabel(l10n.assistantName),
        AppGroup(
          children: [
            AppListRow(
              title: l10n.assistantPast,
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => unawaited(openAssistant(context)),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sectionGap),
      ],
    );
  }
}
