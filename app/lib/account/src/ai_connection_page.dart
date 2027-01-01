import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../design/mascot_dialog.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'ai_claude_page.dart';
import 'ai_connections.dart';
import 'plan_controller.dart';

/// Whether the plan read is one without the AI connection: the free plan with
/// nothing granting more. A plan not known locks nothing.
bool _locked(PlanView plan) => plan is PlanKnown && plan.standing.canBuy;

/// Whether 설정 has its "AI 연결" row: not where the connection is locked, the
/// build cannot sell and the account has no connection left to cut. A list that
/// cannot be read keeps the row, whose page says so.
bool aiConnectionShown(WidgetRef ref) {
  if (!_locked(ref.watch(planProvider))) return true;
  if (ref.watch(purchaseOfferProvider) != null) return true;
  final connections = ref.watch(aiConnectionsProvider);
  return connections.hasError || (connections.value?.isNotEmpty ?? false);
}

/// "AI 연결" on 설정's first page.
class AiConnectionRow extends ConsumerWidget {
  const AiConnectionRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingsRow(
      icon: AppGlyph.plug,
      title: l10n.aiSection,
      value: _locked(ref.watch(planProvider)) ? l10n.aiLocked : null,
      trailing: const SettingsChevron(),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const AiConnectionPage())),
    );
  }
}

/// The AIs to connect while none is, and after that the connections, each to
/// cut, what to say in one, and the AIs not connected yet. Choosing an AI on a
/// locked plan says it takes 플러스.
class AiConnectionPage extends ConsumerStatefulWidget {
  const AiConnectionPage({super.key});

  @override
  ConsumerState<AiConnectionPage> createState() => _AiConnectionPageState();
}

class _AiConnectionPageState extends ConsumerState<AiConnectionPage> {
  /// Whether a connection was made from this page just now.
  var _fresh = false;

  /// The clients being cut.
  final _cutting = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connections = ref.watch(aiConnectionsProvider);
    final locked = _locked(ref.watch(planProvider));
    return SettingsPage(
      title: l10n.aiSection,
      children: connections.when(
        skipLoadingOnRefresh: true,
        loading: () => [
          SettingsGroup(
            children: [
              SettingsRow(
                title: l10n.aiConnected,
                trailing: SettingsProgress(l10n.aiConnected),
              ),
            ],
          ),
        ],
        error: (_, _) => [
          SettingsGroup(
            children: [
              SettingsRow(
                title: l10n.aiListFailed,
                subtitle: l10n.retry,
                onTap: () => ref.invalidate(aiConnectionsProvider),
              ),
            ],
          ),
        ],
        data: (connections) => connections.isEmpty
            ? [
                SettingsGroup(
                  children: [
                    _claudeRow(l10n, locked),
                    _chatGptRow(l10n, locked),
                  ],
                ),
              ]
            : _linked(l10n, connections, locked),
      ),
    );
  }

  List<Widget> _linked(
    AppLocalizations l10n,
    List<AiConnection> connections,
    bool locked,
  ) {
    final more = [
      if (!connections.any((one) => one.isClaude)) _claudeRow(l10n, locked),
      if (!connections.any((one) => one.isChatGpt)) _chatGptRow(l10n, locked),
    ];
    final notes = ref.watch(aiNoteNamesProvider);
    final sayings = notes.isEmpty
        ? [l10n.aiSayMake, l10n.aiSayPick]
        : [
            l10n.aiSayMake,
            l10n.aiSayAdd(notes.first),
            l10n.aiSayFix(notes.elementAtOrNull(1) ?? notes.first),
          ];
    return [
      if (_fresh) const _Fresh(),
      SettingsGroup(
        children: [
          for (final one in connections)
            _Connection(
              one,
              cutting: _cutting.contains(one.clientId),
              onCut: () => _cut(one),
            ),
        ],
      ),
      if (!locked)
        SettingsGroup(
          header: l10n.aiSayHeader(connections.first.name),
          children: [
            for (final words in sayings)
              SettingsRow(
                title: words,
                trailing: Builder(
                  builder: (context) => Semantics(
                    label: l10n.aiCopy,
                    child: AppIcon(
                      AppGlyph.copy,
                      color: AppColors.of(context).muted,
                    ),
                  ),
                ),
                onTap: () => _copy(words),
              ),
          ],
        ),
      if (more.isNotEmpty) SettingsGroup(header: l10n.aiMore, children: more),
    ];
  }

  Widget _claudeRow(AppLocalizations l10n, bool locked) => SettingsRow(
    title: 'Claude',
    subtitle: l10n.aiPickClaudeNote,
    trailing: const SettingsChevron(),
    onTap: locked ? _offerPlus : _openClaude,
  );

  Widget _chatGptRow(AppLocalizations l10n, bool locked) => SettingsRow(
    title: 'ChatGPT',
    subtitle: l10n.aiPickChatGptNote,
    trailing: const SettingsChevron(),
    onTap: locked
        ? _offerPlus
        : () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const _ComputerPage()),
          ),
  );

  Future<void> _openClaude() async {
    setState(() => _fresh = false);
    final connected = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => const ClaudePage()));
    if (!mounted) return;
    ref.invalidate(aiConnectionsProvider);
    setState(() => _fresh = connected ?? false);
  }

  Future<void> _offerPlus() async {
    final l10n = AppLocalizations.of(context);
    final offer = ref.read(purchaseOfferProvider);
    final asked = await showMascotDialog(
      context,
      title: l10n.aiPlusTitle,
      line: l10n.aiPlusLine,
      action: offer == null ? null : l10n.aiPlusAction,
    );
    if (asked && mounted) await offer?.call(context);
  }

  Future<void> _copy(String words) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).aiCopied;
    await Clipboard.setData(ClipboardData(text: words));
    messenger.showSnackBar(AppNotice(copied));
  }

  Future<void> _cut(AiConnection one) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showAppConfirm(
      context,
      title: l10n.aiCutTitle(one.name),
      consequence: l10n.aiCutWhere(one.name),
      confirmLabel: l10n.aiCutConfirm,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _fresh = false;
      _cutting.add(one.clientId);
    });
    try {
      await ref.read(aiConnectionsServerProvider).revoke(one.clientId);
      if (mounted) ref.invalidate(aiConnectionsProvider);
    } on Exception {
      messenger.showSnackBar(AppNotice(l10n.aiCutFailed));
    } finally {
      if (mounted) setState(() => _cutting.remove(one.clientId));
    }
  }
}

/// That a connection was just made, said as it comes.
class _Fresh extends StatelessWidget {
  const _Fresh();

  static const _mark = 56.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final words = AppLocalizations.of(context).aiClaudeLinked;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s16,
        AppSpace.s8,
        AppSpace.s16,
        AppSpace.s24,
      ),
      child: Column(
        spacing: AppSpace.s12,
        children: [
          Container(
            width: _mark,
            height: _mark,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              AppGlyph.check,
              size: AppSpace.s28,
              color: colors.onPrimary,
            ),
          ),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              keepWords(words),
              semanticsLabel: words,
              textAlign: TextAlign.center,
              style: AppType.wholeFront.copyWith(color: colors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// A connection: its name, the day it was made and "끊기".
class _Connection extends StatelessWidget {
  const _Connection(this.one, {required this.cutting, required this.onCut});

  final AiConnection one;
  final bool cutting;
  final VoidCallback onCut;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final since = l10n.aiConnectedOn(one.grantedAt);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s16,
        AppSpace.s12,
        AppSpace.s4,
        AppSpace.s12,
      ),
      // "끊기" goes under the name and day where one line does not hold both.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.s8,
          children: [
            MergeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    keepWords(one.name),
                    semanticsLabel: one.name,
                    style: AppType.settingsRow.copyWith(color: colors.ink),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpace.s4,
                    children: [
                      AppIcon(
                        AppGlyph.check,
                        size: AppSize.settingsChevron,
                        color: colors.know,
                      ),
                      Flexible(
                        child: Text(
                          keepWords(since),
                          semanticsLabel: since,
                          style: AppType.settingsNote.copyWith(
                            color: colors.know,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (cutting)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
                child: SettingsProgress(l10n.aiCutConfirm),
              )
            else
              Semantics(
                container: true,
                button: true,
                label: l10n.aiCutNamed(one.name),
                onTap: onCut,
                excludeSemantics: true,
                child: AppButton(
                  label: l10n.aiCut,
                  variant: AppButtonVariant.destructive,
                  size: AppButtonSize.settings,
                  onPressed: onCut,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// ChatGPT is connected from a computer: the address to open there.
class _ComputerPage extends StatelessWidget {
  const _ComputerPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shown = webAppUrl.substring('https://'.length);
    return SettingsPage(
      title: l10n.aiConnectTitle('ChatGPT'),
      children: [
        SettingsGroup(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              child: Builder(
                builder: (context) {
                  final colors = AppColors.of(context);
                  Widget text(String words, TextStyle style, Color color) =>
                      Text(
                        keepWords(words),
                        semanticsLabel: words,
                        style: style.copyWith(color: color),
                      );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: text(
                          l10n.aiComputerTitle,
                          AppType.bodyStrong,
                          colors.ink,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s4),
                      text(
                        l10n.aiComputerHow,
                        AppType.settingsNote,
                        colors.muted,
                      ),
                      const SizedBox(height: AppSpace.s12),
                      AiAddress(shown),
                      const SizedBox(height: AppSpace.s16),
                      AppButton(
                        label: l10n.aiCopyAddress,
                        variant: AppButtonVariant.plainPrimary,
                        size: AppButtonSize.settings,
                        onPressed: () => copyAddress(context, webAppUrl),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
