import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_list_row.dart';
import '../../design/app_notice.dart';
import '../../design/app_sheet.dart';
import '../../design/round_check.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'legal.dart';
import 'plan_controller.dart';
import 'purchase_store.dart';

/// Opens the purchase sheet for 플러스 over [context]. Resolves when it
/// closes.
Future<void> showPlusSheet(BuildContext context) =>
    showAppSheet<void>(context, builder: (_) => const PlusSheet());

/// The purchase sheet: the default offering's packages with the store's price,
/// one of them chosen, a month's at first, what paying for it means, and the
/// button that buys it. Cancelling says nothing; a payment on hold, a
/// subscription the store account already holds and a failure say so and keep
/// the sheet.
class PlusSheet extends ConsumerStatefulWidget {
  const PlusSheet({super.key});

  @override
  ConsumerState<PlusSheet> createState() => _PlusSheetState();
}

enum _Notice { pending, owned, failed }

class _PlusSheetState extends ConsumerState<PlusSheet> {
  late final Future<List<PlusPackage>> _offer;
  var _period = PlusPeriod.month;
  var _buying = false;
  var _restoring = false;
  _Notice? _notice;

  @override
  void initState() {
    super.initState();
    final store = ref.read(purchaseStoreProvider);
    _offer = store.ready ? store.offer() : Future.value(const []);
  }

  Future<void> _buy(PlusPackage package) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(planProvider.notifier);
    setState(() {
      _buying = true;
      _notice = null;
    });
    final outcome = await controller.buy(package);
    if (!mounted) return;
    switch (outcome) {
      case Purchased():
        final plan = ref.read(planProvider);
        final shown = plan is PlanKnown && !plan.standing.canBuy;
        navigator.pop();
        messenger.showSnackBar(
          AppNotice(shown ? l10n.plusStarted : l10n.plusStartedSlow),
        );
        return;
      case PurchaseCancelled():
        setState(() => _buying = false);
      case PurchasePending():
        setState(() {
          _buying = false;
          _notice = _Notice.pending;
        });
      case PurchaseAlreadyOwned():
        setState(() {
          _buying = false;
          _notice = _Notice.owned;
        });
      case PurchaseFailed():
        setState(() {
          _buying = false;
          _notice = _Notice.failed;
        });
    }
  }

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() {
      _restoring = true;
      _notice = null;
    });
    final outcome = await ref.read(planProvider.notifier).restore();
    if (!mounted) return;
    setState(() => _restoring = false);
    final plan = ref.read(planProvider);
    if (outcome == RestoreOutcome.restored &&
        plan is PlanKnown &&
        !plan.standing.canBuy) {
      navigator.pop();
    }
    final message = outcome == RestoreOutcome.restored
        ? restoreMessage(l10n, plan)
        : l10n.planRestoreFailed;
    if (message != null) {
      messenger.showSnackBar(AppNotice(message));
    }
  }

  /// The row of [package], ticked while it is the one to buy: the price
  /// charged as its title, over what a year's comes to per month, as App Store
  /// Review asks. A screen reader hears the period's name first.
  Widget _row(PlusPackage package, {required bool chosen}) {
    final l10n = AppLocalizations.of(context);
    final (name, price) = switch (package.period) {
      PlusPeriod.month => (
        l10n.plusMonthly,
        l10n.plusPricePerMonth(package.price),
      ),
      PlusPeriod.year => (
        l10n.plusYearly,
        l10n.plusPricePerYear(package.price),
      ),
    };
    final won = package.wonPerMonth;
    return MergeSemantics(
      child: Semantics(
        label: name,
        child: AppListRow(
          title: price,
          subtitle: won == null ? null : l10n.plusWonPerMonth(won),
          selected: chosen,
          trailing: RoundCheck(on: chosen),
          onTap: _buying || _restoring
              ? null
              : () => setState(() => _period = package.period),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final ready = ref.read(purchaseStoreProvider).ready;
    Widget line(String text, {Color? color}) => Text(
      keepWords(text),
      style: AppType.secondary.copyWith(color: color ?? colors.muted),
    );
    return FutureBuilder<List<PlusPackage>>(
      future: _offer,
      builder: (context, snapshot) {
        final packages = snapshot.data ?? const [];
        final package =
            packages.where((p) => p.period == _period).firstOrNull ??
            packages.firstOrNull;
        final waiting =
            ready && snapshot.connectionState != ConnectionState.done;
        final notice = switch (_notice) {
          _ when !ready => l10n.plusNotReady,
          _ when !waiting && package == null => l10n.plusUnavailable,
          _Notice.pending => l10n.plusPending,
          _Notice.owned => l10n.plusOwned,
          _Notice.failed => l10n.plusFailed,
          null => null,
        };
        return AppSheet(
          title: l10n.plusSheetTitle,
          body: l10n.plusSheetBody,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.s8,
            children: [
              if (waiting) const Center(child: CircularProgressIndicator()),
              if (package != null) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final offered in packages)
                      _row(offered, chosen: offered == package),
                  ],
                ),
                line(switch (package.period) {
                  PlusPeriod.month => l10n.plusRenewsMonthly(package.price),
                  PlusPeriod.year => l10n.plusRenewsYearly(package.price),
                }, color: colors.ink),
                line(l10n.plusCancel, color: colors.ink),
                line(l10n.plusWithdrawal),
              ],
              if (notice != null)
                Semantics(liveRegion: true, child: line(notice)),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  if (ready)
                    AppButton(
                      label: l10n.planRestore,
                      variant: AppButtonVariant.link,
                      loading: _restoring,
                      onPressed: _buying || _restoring ? null : _restore,
                    ),
                  AppButton(
                    label: l10n.termsOfService,
                    variant: AppButtonVariant.link,
                    onPressed: () =>
                        openLegalLink(context, ref, termsOfServiceUrl),
                  ),
                  AppButton(
                    label: l10n.privacyPolicy,
                    variant: AppButtonVariant.link,
                    onPressed: () =>
                        openLegalLink(context, ref, privacyPolicyUrl),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            if (package != null)
              AppButton(
                label: l10n.plusSheetStart,
                size: AppButtonSize.cta,
                loading: _buying,
                onPressed: _buying || _restoring ? null : () => _buy(package),
              ),
          ],
        );
      },
    );
  }
}
