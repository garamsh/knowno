import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_notice.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'legal.dart';
import 'plan_controller.dart';

/// The `mcp` Edge Function on the project's custom domain, which Claude and
/// ChatGPT connect to.
const mcpServerUrl = 'https://api.knowno.app/functions/v1/mcp';

/// The name Claude's add-connector window is filled in with.
const mcpConnectorName = '알아몰라';

/// Claude's add-connector window, filled in with the name and [mcpServerUrl].
final claudeConnectUrl = Uri.parse(
  'https://claude.ai/customize/connectors?modal=add-custom-connector'
  '&connectorName=${Uri.encodeComponent(mcpConnectorName)}'
  '&connectorUrl=${Uri.encodeComponent(mcpServerUrl)}',
);

/// Whether the plan read is one without the AI connection: the free plan with
/// nothing granting more. A plan not known locks nothing.
bool _locked(PlanView plan) => plan is PlanKnown && plan.standing.canBuy;

/// Whether 설정 has its "AI 연결" row: not where the connection is locked and
/// the build cannot sell.
bool aiConnectionShown(WidgetRef ref) =>
    !_locked(ref.watch(planProvider)) ||
    ref.watch(purchaseOfferProvider) != null;

/// "AI 연결" on 설정's first page: locked on the free plan, where it opens the
/// Plus page. A paid plan, an admin and a 무제한 holder get the connection's
/// page, and so does an account whose plan is not known.
class AiConnectionRow extends ConsumerWidget {
  const AiConnectionRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locked = _locked(ref.watch(planProvider));
    final offer = ref.watch(purchaseOfferProvider);
    return SettingsRow(
      icon: AppGlyph.plug,
      title: l10n.aiSection,
      value: locked ? l10n.aiLocked : null,
      trailing: const SettingsChevron(),
      onTap: locked
          ? () => offer?.call(context)
          : () => _push(context, const AiConnectionPage()),
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// The MCP server's address, which a tap copies, how to add it in Claude and
/// in ChatGPT, and what a connection may do.
class AiConnectionPage extends StatelessWidget {
  const AiConnectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget how(String title, Widget page) => SettingsRow(
      title: title,
      trailing: const SettingsChevron(),
      onTap: () => _push(context, page),
    );
    return SettingsPage(
      title: l10n.aiSection,
      children: [
        SettingsGroup(
          note: l10n.aiNote,
          children: [
            SettingsRow(
              title: l10n.aiServerAddress,
              subtitle: mcpServerUrl,
              trailing: Builder(
                builder: (context) =>
                    AppIcon(AppGlyph.copy, color: AppColors.of(context).muted),
              ),
              onTap: () => _copy(context, l10n),
            ),
            how(l10n.aiClaudeTitle, const _ClaudePage()),
            how(
              l10n.aiChatGptTitle,
              _HowPage(
                title: l10n.aiChatGptTitle,
                children: [_Words(l10n.aiChatGptHow)],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context, AppLocalizations l10n) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: mcpServerUrl));
    messenger.showSnackBar(AppNotice(l10n.aiServerCopied));
  }
}

/// How to add the server in Claude: a button that opens its add-connector
/// window filled in, and under it the steps to add it by hand.
class _ClaudePage extends ConsumerWidget {
  const _ClaudePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _HowPage(
      title: l10n.aiClaudeTitle,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s16,
            AppSpace.s16,
            AppSpace.s16,
            0,
          ),
          child: AppButton(
            label: l10n.aiClaudeConnect,
            onPressed: () => openLegalLink(context, ref, claudeConnectUrl),
          ),
        ),
        _Words(l10n.aiClaudeConfirm),
        _Words('${l10n.aiClaudeByHand}\n${l10n.aiClaudeHow}'),
      ],
    );
  }
}

/// One AI's page: [children] in one group.
class _HowPage extends StatelessWidget {
  const _HowPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: title,
    children: [
      SettingsGroup(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ],
      ),
    ],
  );
}

/// Sentences of how to add the server, a line each.
class _Words extends StatelessWidget {
  const _Words(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpace.s16),
    child: Text(
      keepWords(words),
      semanticsLabel: words,
      style: AppType.settingsRow.copyWith(color: AppColors.of(context).ink),
    ),
  );
}
