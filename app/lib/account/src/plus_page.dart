import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_notice.dart';
import '../../design/round_check.dart';
import '../../design/screen_skeleton.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'legal.dart';
import 'plan.dart';
import 'plan_controller.dart';
import 'plan_page.dart';
import 'purchase_store.dart';

/// Opens [PlusPage] over [context], resolving once it is closed.
Future<void> showPlusPage(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PlusPage()));

/// The page of 플러스: what it gives, then, for who may buy it, the default
/// offering's packages at the store's prices, a month's chosen at first, and
/// the button that opens the store's payment, or, for who bought it, the plan
/// and 구독 관리. It turns to the second as the plan does.
///
/// A purchase closes it. Cancelling says nothing; a payment on hold, a
/// subscription the store account already holds and a failure are said over
/// the button and keep it.
class PlusPage extends ConsumerStatefulWidget {
  const PlusPage({super.key});

  @override
  ConsumerState<PlusPage> createState() => _PlusPageState();
}

enum _Notice { pending, owned, failed }

class _PlusPageState extends ConsumerState<PlusPage> {
  late Future<List<PlusPackage>> _offer = _askOffer();
  var _period = PlusPeriod.month;
  var _buying = false;
  var _restoring = false;
  _Notice? _notice;

  bool get _busy => _buying || _restoring;

  @override
  void initState() {
    super.initState();
    // A photo may have been used, or the plan changed, since the last read.
    Future.microtask(() {
      // A first read still under way is as fresh as a read gets.
      if (mounted &&
          ref.read(planProvider.exists) &&
          ref.read(planProvider) is! PlanLoading) {
        ref.read(planProvider.notifier).refreshOnOpen(keep: true);
      }
    });
  }

  Future<List<PlusPackage>> _askOffer() =>
      ref.read(purchaseStoreProvider).offer();

  Future<void> _buy(PlusPackage package) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = ref.read(planProvider.notifier);
    setState(() {
      _buying = true;
      _notice = null;
    });
    final outcome = await controller.buy(package);
    // A purchase that ends after the page was left is still said, over the
    // screen the user is on.
    if (!mounted && outcome is! Purchased) return;
    switch (outcome) {
      case Purchased():
        final plan = container.read(planProvider);
        final shown = plan is PlanKnown && !plan.standing.canBuy;
        if (mounted) navigator.pop();
        messenger.showSnackBar(
          AppNotice(shown ? l10n.plusStarted : l10n.plusStartedSlow),
        );
        return;
      case PurchaseCancelled():
        setState(() => _buying = false);
      case PurchasePending():
        _say(_Notice.pending);
      case PurchaseAlreadyOwned():
        _say(_Notice.owned);
      case PurchaseFailed():
        _say(_Notice.failed);
    }
  }

  void _say(_Notice notice) => setState(() {
    _buying = false;
    _notice = notice;
  });

  /// Restores, and closes the page where it brought the plan to who had none.
  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final before = ref.read(planProvider);
    setState(() {
      _restoring = true;
      _notice = null;
    });
    final outcome = await ref.read(planProvider.notifier).restore();
    if (!mounted) return;
    final plan = ref.read(planProvider);
    if (outcome == RestoreOutcome.restored &&
        before is PlanKnown &&
        before.standing.canBuy &&
        plan is PlanKnown &&
        !plan.standing.canBuy) {
      navigator.pop();
    } else {
      setState(() => _restoring = false);
    }
    final message = outcome == RestoreOutcome.restored
        ? restoreMessage(l10n, plan)
        : l10n.planRestoreFailed;
    if (message != null) messenger.showSnackBar(AppNotice(message));
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: plainTheme(Theme.of(context).brightness),
    child: Builder(builder: _page),
  );

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = ref.watch(planProvider);
    final photos = ref.watch(plusPhotosProvider).value;
    // A purchase under way closes the page itself, so it does not turn first.
    final held = !_busy && plan is PlanKnown && !plan.standing.canBuy
        ? plan.standing
        : null;
    return FutureBuilder(
      future: _offer,
      builder: (context, offer) {
        final packages = offer.data ?? const <PlusPackage>[];
        final package =
            packages.where((p) => p.period == _period).firstOrNull ??
            packages.firstOrNull;
        final asking = offer.connectionState != ConnectionState.done;
        final content = [
          ScreenTitle(l10n.plusTitle),
          const SizedBox(height: AppSpace.s16),
          _Perk(photos == null ? l10n.plusMorePhotos : l10n.plusPhotos(photos)),
          const SizedBox(height: AppSpace.s8),
          _Perk(l10n.aiSection),
          // A free account's photos, which 설정 leads here to see.
          if (plan case PlanKnown(:final standing) when standing.canBuy)
            if ((standing.photosUsed, standing.photoLimit) case (
              final used?,
              final limit?,
            )) ...[
              const SizedBox(height: AppSpace.s16),
              _Line(
                used > limit
                    ? l10n.planPhotosGone(limit)
                    : l10n.planPhotosUsed(used, limit),
              ),
            ],
          const SizedBox(height: AppSpace.s32),
          if (held != null) ...[
            if (held.fromStore) _Held(held),
          ] else if (package != null)
            for (final (i, offered) in packages.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.s12),
              _Choice(
                offered,
                chosen: offered == package,
                onTap: _busy
                    ? null
                    : () => setState(() => _period = offered.period),
              ),
            ]
          else
            // The room of the two choices, so nothing moves as they come.
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 2 * AppSize.planChoice + AppSpace.s12,
              ),
              child: Center(
                child: asking
                    ? SizedBox.square(
                        dimension: AppSpace.s24,
                        child: CircularProgressIndicator(
                          color: AppColors.of(context).ink2,
                          semanticsLabel: l10n.plusLoading,
                        ),
                      )
                    : Semantics(
                        liveRegion: true,
                        child: Text(
                          keepWords(l10n.plusUnavailable),
                          semanticsLabel: l10n.plusUnavailable,
                          textAlign: TextAlign.center,
                          style: AppType.body.copyWith(
                            color: AppColors.of(context).muted,
                          ),
                        ),
                      ),
              ),
            ),
        ];
        final notice = switch (_notice) {
          _ when held != null => null,
          _Notice.pending => l10n.plusPending,
          _Notice.owned => l10n.plusOwned,
          _Notice.failed => l10n.plusFailed,
          null => null,
        };
        final foot = [
          if (notice != null) ...[
            _Line(notice, live: true),
            const SizedBox(height: AppSpace.s12),
          ],
          if (held != null) ...[
            if (held.fromStore)
              AppButton(
                label: l10n.planManage,
                variant: AppButtonVariant.plainOutline,
                onPressed: () => manageSubscription(context, ref),
              ),
          ] else if (package != null) ...[
            _Line(switch (package.period) {
              PlusPeriod.month => l10n.plusRenewsMonthly,
              PlusPeriod.year => l10n.plusRenewsYearly,
            }),
            // A refund of the App Store's is Apple's to decide.
            if (defaultTargetPlatform == TargetPlatform.android)
              _Line(l10n.plusRefundTerms),
            const SizedBox(height: AppSpace.s12),
            // Said by a screen reader as the payment starts.
            MergeSemantics(
              child: Semantics(
                liveRegion: _buying,
                child: AppButton(
                  label: l10n.plusStart,
                  variant: AppButtonVariant.plainPrimary,
                  loading: _buying,
                  loadingLabel: l10n.plusBuying,
                  onPressed: _busy ? null : () => _buy(package),
                ),
              ),
            ),
          ] else if (!asking)
            AppButton(
              label: l10n.retry,
              variant: AppButtonVariant.plainOutline,
              onPressed: () => setState(() {
                _offer = _askOffer();
              }),
            ),
          _links(context, l10n),
        ];
        return Scaffold(
          appBar: AppBar(toolbarHeight: AppButton.barHeight(context)),
          body: SafeArea(
            top: false,
            // The foot stands at the bottom, or after the content where a large
            // text size or a small phone leaves no room between them.
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.gutter,
                    0,
                    AppSpace.gutter,
                    AppSpace.s24,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: content,
                    ),
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.gutter,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: foot,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _links(BuildContext context, AppLocalizations l10n) {
    Widget link(
      String label,
      VoidCallback? onPressed, {
      bool loading = false,
    }) => AppButton(
      label: label,
      variant: AppButtonVariant.link,
      loading: loading,
      onPressed: onPressed,
    );
    Widget legal(String label, Uri uri) =>
        link(label, () => openLegalLink(context, ref, uri));
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpace.s8,
      children: [
        link(l10n.planRestore, _busy ? null : _restore, loading: _restoring),
        legal(l10n.termsOfService, termsOfServiceUrl),
        legal(l10n.plusRefunds, refundTermsUrl),
        legal(l10n.privacyPolicy, privacyPolicyUrl),
      ],
    );
  }
}

/// Something 플러스 gives, after a tick.
class _Perk extends StatelessWidget {
  const _Perk(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpace.s12,
    children: [
      const AppIcon(AppGlyph.check),
      Expanded(
        child: Text(
          keepWords(text),
          semanticsLabel: text,
          style: AppType.wholeAdded,
        ),
      ),
    ],
  );
}

/// A centred line of the page's foot, said as it appears where [live].
class _Line extends StatelessWidget {
  const _Line(this.text, {this.live = false});

  final String text;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: live,
      child: Text(
        keepWords(text),
        semanticsLabel: text,
        textAlign: TextAlign.center,
        style: AppType.offer.copyWith(
          fontWeight: FontWeight.w500,
          color: live ? colors.ink : colors.muted,
        ),
      ),
    );
  }
}

/// A box of the page inside a line, [chosen] in the accent's.
class _Box extends StatelessWidget {
  const _Box({required this.child, this.chosen = false, this.onTap});

  final Widget child;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.row),
      side: chosen
          ? BorderSide(color: colors.accent, width: AppSize.planLineChosen)
          : BorderSide(color: colors.outline, width: AppSize.planLine),
    );
    return Material(
      color: colors.surface,
      shape: shape,
      child: InkWell(customBorder: shape, onTap: onTap, child: child),
    );
  }
}

/// A package to choose: its period, with the store's price at the end, and
/// under a year's what it comes to a month. Faint while it cannot be pressed.
class _Choice extends StatelessWidget {
  const _Choice(this.package, {required this.chosen, required this.onTap});

  final PlusPackage package;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, price) = switch (package.period) {
      PlusPeriod.month => (
        l10n.plusMonthly,
        l10n.plusPricePerMonth(package.price),
      ),
      PlusPeriod.year => (
        l10n.plusYearly,
        l10n.plusPricePerYear(package.price),
      ),
    };
    final won = switch (package.wonPerMonth) {
      null => null,
      final won => l10n.plusWonPerMonth(won),
    };
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      enabled: onTap != null,
      label: [title, price, ?won].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? AppFade.heldLabel : 1,
        child: _Box(
          chosen: chosen,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.planChoice),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s12,
              ),
              child: Row(
                spacing: AppSpace.s12,
                children: [
                  RoundCheck(on: chosen),
                  Text(title, style: AppType.headline),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          package.price,
                          textAlign: TextAlign.end,
                          style: AppType.wholeFront,
                        ),
                        if (won != null)
                          Text(
                            keepWords(won),
                            textAlign: TextAlign.end,
                            style: AppType.caption.copyWith(
                              color: AppColors.of(context).muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The plan of who bought 플러스: how often it is paid for, when next or when it
/// ends, and the month's photos.
class _Held extends ConsumerWidget {
  const _Held(this.standing);

  final PlanStanding standing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final plan = switch (ref.watch(plusPeriodProvider).value) {
      PlusPeriod.month => l10n.plusHeldMonthly,
      PlusPeriod.year => l10n.plusHeldYearly,
      null => planName(l10n, standing.plan),
    };
    Widget row(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
      child: MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpace.s12,
          children: [
            Text(
              name,
              style: AppType.body.copyWith(color: AppColors.of(context).muted),
            ),
            Text(
              value,
              style: AppType.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
    return _Box(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s20,
          vertical: AppSpace.s8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(l10n.plusPlan, plan),
            if (standing.renewsOn case final renewsOn?)
              row(l10n.plusNextPayment, l10n.plusDate(renewsOn))
            else if (standing.endsOn case final endsOn?)
              row(l10n.plusAvailable, l10n.plusEnds(endsOn)),
            if ((standing.photosUsed, standing.photoLimit)
                case (final used?, final limit?) when standing.photosByMonth)
              row(
                l10n.plusPhotosThisMonth,
                l10n.plusPhotosUsed(math.min(used, limit), limit),
              ),
          ],
        ),
      ),
    );
  }
}
