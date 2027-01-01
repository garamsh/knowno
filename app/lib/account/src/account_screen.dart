import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_icon.dart';
import '../../design/settings_list.dart';
import '../../design/theme.dart';
import '../../design/theme_choice.dart';
import '../../l10n/app_localizations.dart';
import 'about_page.dart';
import 'account_page.dart';
import 'account_state.dart';
import 'ai_connection_page.dart';
import 'appearance_page.dart';
import 'plan_controller.dart';
import 'plan_page.dart';
import 'providers.dart';

/// The settings screen's first page (ADR 0369): the signed-in account, which
/// opens 계정; the plan and the AI connection; and 학습, 화면 and 앱 정보.
/// Everything else is on the page a row opens.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({
    super.key,
    required this.syncSummary,
    required this.syncRow,
    required this.studyRows,
  });

  /// Where sync stands, in a line under the email, as its caller draws it.
  final Widget syncSummary;

  /// 계정's row on sync, as its caller draws it.
  final Widget syncRow;

  /// The rows of 학습, as their callers draw them; watched as 학습 is drawn,
  /// so that a row may be left out.
  final List<Widget> Function(WidgetRef ref) studyRows;

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  @override
  void initState() {
    super.initState();
    // The plan may have changed since the last read: a store event, an admin.
    Future.microtask(() {
      // A first read still under way is as fresh as a read gets.
      if (mounted &&
          ref.read(planProvider.exists) &&
          ref.read(planProvider) is! PlanLoading) {
        ref.read(planProvider.notifier).refreshOnOpen();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(accountStateProvider);
    final theme = ref.watch(themeModeProvider);
    return SettingsPage(
      title: l10n.accountTitle,
      large: true,
      children: [
        // The gate leaves this screen once no account is signed in.
        if (state case SignedIn(:final email)) ...[
          SettingsGroup(
            children: [
              _AccountCard(
                email: email,
                syncSummary: widget.syncSummary,
                onTap: () => _open((_) => AccountPage(syncRow: widget.syncRow)),
              ),
            ],
          ),
          SettingsGroup(
            icons: true,
            children: [
              const PlanRow(),
              if (aiConnectionShown(ref)) const AiConnectionRow(),
            ],
          ),
        ],
        SettingsGroup(
          icons: true,
          children: [
            SettingsRow(
              icon: AppGlyph.stack,
              title: l10n.settingsStudy,
              trailing: const SettingsChevron(),
              onTap: () => _open((_) => _StudyPage(rows: widget.studyRows)),
            ),
            SettingsRow(
              icon: AppGlyph.contrast,
              title: l10n.displaySection,
              value: themeName(l10n, theme),
              trailing: const SettingsChevron(),
              onTap: () => _open((_) => const AppearancePage()),
            ),
            SettingsRow(
              icon: AppGlyph.info,
              title: l10n.aboutTitle,
              value: ref.watch(appVersionProvider),
              trailing: const SettingsChevron(),
              onTap: () => _open((_) => const AboutPage()),
            ),
          ],
        ),
      ],
    );
  }

  void _open(WidgetBuilder page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: page));
}

/// "학습": the study settings' rows.
class _StudyPage extends ConsumerWidget {
  const _StudyPage({required this.rows});

  final List<Widget> Function(WidgetRef ref) rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPage(
    title: AppLocalizations.of(context).settingsStudy,
    children: [SettingsGroup(children: rows(ref))],
  );
}

/// The signed-in account at the top: the initial of its email, the email on
/// one line, and where sync stands under it.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.email,
    required this.syncSummary,
    required this.onTap,
  });

  final String? email;
  final Widget syncSummary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final strong = AppType.settingsRow.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.ink,
    );
    final email = this.email;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSize.settingsAccount,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: AppSize.avatar,
                      height: AppSize.avatar,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.hairline,
                        shape: BoxShape.circle,
                      ),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          email == null || email.isEmpty
                              ? ''
                              : email.characters.first.toUpperCase(),
                          style: strong,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          email ?? AppLocalizations.of(context).signedIn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: strong,
                        ),
                        syncSummary,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  const SettingsChevron(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
