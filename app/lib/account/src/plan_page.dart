import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_icon.dart';
import '../../design/app_notice.dart';
import '../../design/settings_list.dart';
import '../../l10n/app_localizations.dart';
import 'account_state.dart';
import 'legal.dart';
import 'providers.dart';
import 'plan.dart';
import 'plan_controller.dart';
import 'plus_page.dart';
import 'purchase_store.dart';

/// The name a user reads for [plan].
String planName(AppLocalizations l10n, Plan plan) => switch (plan) {
  Plan.free => l10n.planFree,
  Plan.plus => l10n.planPlus,
  Plan.pro => l10n.planPro,
};

/// "내 플랜" on 설정's first page, with the plan's name: whoever is offered
/// 플러스 gets the Plus page from it, and everyone else 내 플랜. A plan that
/// could not be read says so, and a tap reads it again.
class PlanRow extends ConsumerWidget {
  const PlanRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(planProvider);
    final offer = ref.watch(purchaseOfferProvider);
    final (value, onTap) = switch (view) {
      PlanLoading() => (null, null),
      PlanUnknown() => (
        l10n.planLoadFailed,
        ref.read(planProvider.notifier).refresh,
      ),
      PlanKnown(:final standing) => (
        planName(l10n, standing.plan),
        offer != null
            ? () => offer(context)
            : () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => const PlanPage())),
      ),
    };
    return SettingsRow(
      icon: AppGlyph.star,
      title: l10n.planTitle,
      value: value,
      trailing: view is PlanLoading
          ? SettingsProgress(l10n.planTitle)
          : const SettingsChevron(),
      onTap: onTap,
    );
  }
}

/// "내 플랜", as the server answers it: the plan, the photos used of the
/// limit and, on a store subscription, the next renewal; then 구독 관리, 환불
/// 요청 where the App Store, which takes the request in the app, sold it, and
/// 구매 복원, with how to cancel and be refunded under them. An admin and a
/// 무제한 holder have nothing to buy and see no second group.
class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({super.key});

  @override
  ConsumerState<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends ConsumerState<PlanPage> {
  var _restoring = false;
  var _refunding = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The gate leaves the page once no account is signed in; until it has,
    // no plan is shown for no account.
    final view = ref.watch(accountStateProvider) is SignedIn
        ? ref.watch(planProvider)
        : const PlanLoading();
    final standing = view is PlanKnown ? view.standing : null;
    final fromStore = standing?.fromStore ?? false;
    // Said once the store has answered, so that no line changes under the user.
    final bought = fromStore ? ref.watch(plusBoughtHereProvider) : null;
    final refundable = bought?.value == PlusStore.appStore;
    final help = bought == null || !bought.hasValue
        ? null
        : switch (bought.value) {
            PlusStore.appStore => l10n.planHelpAppStore,
            PlusStore.googlePlay => l10n.planHelpGooglePlay,
            null => l10n.planHelpElsewhere,
          };
    return SettingsPage(
      title: l10n.planTitle,
      children: [
        SettingsGroup(
          children: switch (view) {
            PlanLoading() => [
              SettingsRow(
                title: l10n.planRowPlan,
                trailing: SettingsProgress(l10n.planTitle),
              ),
            ],
            PlanUnknown() => [
              SettingsRow(
                title: l10n.planRowPlan,
                value: l10n.planLoadFailed,
                onTap: ref.read(planProvider.notifier).refresh,
              ),
            ],
            PlanKnown(:final standing) => [
              _planRow(context, l10n, standing),
              if (planPhotos(l10n, standing) case final photos?)
                SettingsRow(
                  title: standing.photosByMonth
                      ? l10n.planPhotosMonth
                      : l10n.planPhotosDay,
                  value: photos,
                ),
              if (standing.fromStore)
                if (standing.renewsOn case final renewsOn?)
                  SettingsRow(
                    title: l10n.planRenewal,
                    value: l10n.planDate(renewsOn),
                  )
                else if (standing.endsOn case final endsOn?)
                  SettingsRow(
                    title: l10n.planPeriod,
                    value: l10n.planUntil(endsOn),
                  ),
            ],
          },
        ),
        if (fromStore)
          SettingsGroup(
            note: help,
            children: [
              SettingsRow(
                title: l10n.planManage,
                trailing: const SettingsChevron(),
                onTap: () => manageSubscription(context, ref),
              ),
              if (refundable)
                SettingsRow(
                  title: l10n.planRefund,
                  trailing: const SettingsChevron(),
                  onTap: _refunding ? null : _requestRefund,
                ),
              SettingsRow(
                title: l10n.planRestore,
                trailing: _restoring
                    ? SettingsProgress(l10n.planRestoring)
                    : null,
                onTap: _restoring ? null : _restore,
              ),
            ],
          ),
      ],
    );
  }

  /// The plan's name, and for a store subscription how often it is paid for,
  /// which opens the Plus page.
  Widget _planRow(
    BuildContext context,
    AppLocalizations l10n,
    PlanStanding standing,
  ) {
    final period = standing.fromStore
        ? ref.watch(plusPeriodProvider).value
        : null;
    return SettingsRow(
      title: l10n.planRowPlan,
      value: switch (period) {
        PlusPeriod.month => l10n.plusHeldMonthly,
        PlusPeriod.year => l10n.plusHeldYearly,
        null => planName(l10n, standing.plan),
      },
      trailing: standing.fromStore ? const SettingsChevron() : null,
      onTap: standing.fromStore ? () => showPlusPage(context) : null,
    );
  }

  /// Opens the App Store's sheet, and says only whether it took the request:
  /// Apple decides it later.
  Future<void> _requestRefund() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _refunding = true);
    final outcome = await ref.read(purchaseStoreProvider).requestRefund();
    if (mounted) setState(() => _refunding = false);
    final message = switch (outcome) {
      RefundOutcome.requested => l10n.planRefundRequested,
      RefundOutcome.cancelled => null,
      RefundOutcome.failed => l10n.planRefundFailed,
    };
    if (message != null) messenger.showSnackBar(AppNotice(message));
  }

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _restoring = true);
    final outcome = await ref.read(planProvider.notifier).restore();
    if (mounted) setState(() => _restoring = false);
    final message = outcome == RestoreOutcome.restored
        ? restoreMessage(l10n, ref.read(planProvider))
        : l10n.planRestoreFailed;
    if (message != null) {
      messenger.showSnackBar(AppNotice(message));
    }
  }
}

/// Opens the store's page that manages the subscription, and says so when
/// none opens.
Future<void> manageSubscription(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final url = await ref.read(purchaseStoreProvider).managementUrl();
  if (!context.mounted) return;
  if (url == null || !await ref.read(linkOpenerProvider)(url)) {
    messenger.showSnackBar(AppNotice(l10n.linkNotOpened));
  }
}

/// The photos read of the limit, as a row's value; null where the server
/// names neither.
String? planPhotos(AppLocalizations l10n, PlanStanding standing) =>
    switch ((standing.photosUsed, standing.photoLimit)) {
      (final used?, final limit?) =>
        used > limit
            ? l10n.planPhotosGone(limit)
            : l10n.planPhotosCount(used, limit),
      (_, null) => l10n.planNoLimit,
      _ => null,
    };
