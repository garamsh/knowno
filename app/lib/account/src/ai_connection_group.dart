import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_notice.dart';
import '../../design/app_section_label.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'plan_controller.dart';

/// The `mcp` Edge Function on the project's custom domain, which Claude and
/// ChatGPT connect to.
const mcpServerUrl = 'https://api.knowno.app/functions/v1/mcp';

/// 설정's "AI 연결": the MCP server's address and how to add it in Claude and
/// in ChatGPT, and what a connection may do. It needs no server, so it is
/// drawn whatever the account's state. On the free plan it is one locked row
/// that opens the purchase sheet, and where the build cannot sell it is not
/// drawn at all; a paid plan, an admin and a 무제한
/// holder see it whole, and so does an account whose plan is not known.
class AiConnectionGroup extends ConsumerWidget {
  const AiConnectionGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final plan = ref.watch(planProvider);
    final offer = ref.watch(purchaseOfferProvider);
    final locked = plan is PlanKnown && plan.standing.canBuy;
    if (locked && offer == null) return const SizedBox.shrink();
    final lock = AppIcon(AppGlyph.lock, color: colors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionLabel(l10n.aiSection),
        if (locked)
          AppGroup(
            children: [
              AppListRow(
                title: l10n.aiLocked,
                trailing: lock,
                onTap: () => offer?.call(context),
              ),
            ],
          )
        else ...[
          AppGroup(
            children: [
              AppListRow(
                title: l10n.aiServerAddress,
                subtitle: mcpServerUrl,
                onTap: () => _copy(context, l10n),
              ),
              AppListRow(title: 'Claude', subtitle: l10n.aiClaudeHow),
              AppListRow(title: 'ChatGPT', subtitle: l10n.aiChatGptHow),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
            child: Text(
              keepWords(l10n.aiNote),
              semanticsLabel: l10n.aiNote,
              style: AppType.caption.copyWith(color: colors.muted),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.sectionGap),
      ],
    );
  }

  Future<void> _copy(BuildContext context, AppLocalizations l10n) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: mcpServerUrl));
    messenger.showSnackBar(AppNotice(l10n.aiServerCopied));
  }
}
