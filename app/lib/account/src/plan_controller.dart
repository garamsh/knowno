import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'account_state.dart';
import 'plan.dart';
import 'plus_page.dart';
import 'providers.dart';
import 'purchase_store.dart';

/// The server that answers the account's plan. The composition site
/// overrides it; unoverridden, the plan is unknown and nothing is offered.
final planServerProvider = Provider<PlanServer>(
  (ref) => const UnavailablePlanServer(),
);

/// The store the app buys through. The composition site overrides it;
/// unoverridden, purchases are not ready.
final purchaseStoreProvider = Provider<PurchaseStore>(
  (ref) => const UnavailablePurchaseStore(),
);

/// The time now, against which a plan's renewal is past; tests replace it.
final planClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// What the app knows of the account's plan.
sealed class PlanView {
  const PlanView();
}

/// The server has not answered yet.
final class PlanLoading extends PlanView {
  const PlanLoading();
}

/// The server's answer.
final class PlanKnown extends PlanView {
  const PlanKnown(this.standing);

  final PlanStanding standing;
}

/// The server could not answer. Nothing is offered or locked on a plan that
/// is not known.
final class PlanUnknown extends PlanView {
  const PlanUnknown();
}

/// How long after a sync opening 설정 asks for no other: the server allows 10 in
/// 10 minutes, and a purchase or a restore needs one.
const syncOnOpenEvery = Duration(minutes: 3);

/// The account's plan, kept as the server answers it: read when an account
/// signs in, when 설정 opens and after a purchase or a restore. Where the answer
/// is or may be behind the store, the server is asked to sync. It names the store's customer as the
/// signed-in user and forgets it at sign-out.
final planProvider = NotifierProvider<PlanController, PlanView>(
  PlanController.new,
);

/// Whether the account's plan is above Free; null while the server has not
/// said.
final paidPlanProvider = Provider<bool?>(
  (ref) => switch (ref.watch(planProvider)) {
    PlanKnown(:final standing) => !standing.canBuy,
    PlanLoading() || PlanUnknown() => null,
  },
);

class PlanController extends Notifier<PlanView> {
  UserId? _user;
  var _epoch = 0;
  DateTime? _syncedAt;

  @override
  PlanView build() {
    ref.onDispose(() => _epoch++);
    ref.listen(accountStateProvider, (_, next) => _follow(next));
    // The first state is followed after build returns, which cannot set the
    // state it returns itself.
    final first = ref.read(accountStateProvider);
    Future.microtask(() => _follow(first));
    return const PlanLoading();
  }

  Future<void> _follow(AccountState account) async {
    final store = ref.read(purchaseStoreProvider);
    switch (account) {
      case SignedIn(:final userId):
        if (userId == _user) return;
        _user = userId;
        _syncedAt = null;
        final epoch = ++_epoch;
        state = const PlanLoading();
        await store.signIn(userId);
        if (epoch == _epoch) await _read(userId, epoch);
      case SignedOut() || AccountUnavailable():
        if (_user == null) return;
        _user = null;
        _epoch++;
        state = const PlanLoading();
        await store.signOut();
    }
  }

  /// Reads the plan and, once, has the server sync and reads again where the
  /// answer is behind the store, or, as a screen is [opening], shows a store plan
  /// that a refund may have ended: a notice that never came is made up for here.
  Future<void> _read(
    UserId user,
    int epoch, {
    bool opening = false,
    bool keep = false,
  }) async {
    await _ask(user, epoch, keep: keep);
    if (epoch != _epoch) return;
    final mayBeBehind = opening && _storePlanToSync(state);
    if (!mayBeBehind && !await _behindStore(state)) return;
    if (epoch != _epoch) return;
    await _sync();
    await _ask(user, epoch, keep: keep);
  }

  /// Whether [view] shows a store's plan and the last sync is long enough ago.
  bool _storePlanToSync(PlanView view) {
    if (view is! PlanKnown || !view.standing.fromStore) return false;
    final last = _syncedAt;
    return last == null ||
        ref.read(planClockProvider)().difference(last) >= syncOnOpenEvery;
  }

  Future<void> _sync() {
    _syncedAt = ref.read(planClockProvider)();
    return ref.read(planServerProvider).sync();
  }

  /// Whether [view] shows a renewal that is past, or the free plan to a user
  /// the store says holds 플러스.
  Future<bool> _behindStore(PlanView view) async {
    if (view is! PlanKnown) return false;
    final standing = view.standing;
    if (standing.canBuy) return ref.read(purchaseStoreProvider).holdsPlus();
    final renews = standing.renewsOn;
    return renews != null && renews.isBefore(ref.read(planClockProvider)());
  }

  /// Asks the server once. A failed read leaves a plan already shown where it
  /// is to [keep].
  Future<void> _ask(UserId user, int epoch, {bool keep = false}) async {
    PlanView next;
    try {
      next = PlanKnown(await ref.read(planServerProvider).read(user));
    } on PlanUnavailable {
      if (keep && epoch == _epoch && state is PlanKnown) return;
      next = const PlanUnknown();
    }
    if (epoch == _epoch) state = next;
  }

  /// Asks the server for the plan again, from the answer it gives now.
  Future<void> refresh() async {
    final user = _user;
    if (user == null) return;
    await _read(user, _epoch);
  }

  /// Asks again as a screen that shows the plan opens. The plan already shown
  /// stays while it does, and where the read fails too if [keep].
  Future<void> refreshOnOpen({bool keep = false}) async {
    final user = _user;
    if (user == null) return;
    await _read(user, _epoch, opening: true, keep: keep);
  }

  /// Buys [package], then refreshes the plan after a purchase.
  Future<PurchaseOutcome> buy(PlusPackage package) async {
    final outcome = await ref.read(purchaseStoreProvider).buy(package);
    if (outcome is Purchased) await _syncThenRefresh();
    return outcome;
  }

  /// Restores the store account's purchases, then refreshes the plan.
  Future<RestoreOutcome> restore() async {
    final outcome = await ref.read(purchaseStoreProvider).restore();
    if (outcome == RestoreOutcome.restored) await _syncThenRefresh();
    return outcome;
  }

  /// Has the server read the store now, then reads the plan: whatever the
  /// sync answered, the plan is read after it.
  Future<void> _syncThenRefresh() async {
    await _sync();
    await refresh();
  }
}

/// Where the store plan shown was bought, as [PurchaseStore.boughtHere] says;
/// asked again as the plan changes.
final plusBoughtHereProvider = FutureProvider.autoDispose<PlusStore?>((ref) {
  ref.watch(planProvider);
  return ref.watch(purchaseStoreProvider).boughtHere();
});

/// How often the store plan shown is paid for, as [PurchaseStore.heldPeriod]
/// says; asked again as the plan changes.
final plusPeriodProvider = FutureProvider.autoDispose<PlusPeriod?>((ref) {
  ref.watch(planProvider);
  return ref.watch(purchaseStoreProvider).heldPeriod();
});

/// How long after an answer without 플러스's photos they are asked for again.
const plusPhotosAgainAfter = Duration(seconds: 10);

/// The photos a month 플러스 lets through, asked for until the server says while
/// something shows them; null until then.
final plusPhotosProvider = FutureProvider.autoDispose<int?>((ref) async {
  Timer? again;
  ref.onDispose(() => again?.cancel());
  final (:photos, pdfMegabytes: _) = await ref
      .watch(planServerProvider)
      .plusLimits();
  if (photos == null && ref.mounted) {
    again = Timer(plusPhotosAgainAfter, ref.invalidateSelf);
  }
  return photos;
});

/// What to say after a restore that did not throw, from the plan the server
/// answered after it: a store's plan restored, any other plan found nothing
/// to restore, and a plan that cannot be read nothing, as its retry row says.
String? restoreMessage(AppLocalizations l10n, PlanView view) => switch (view) {
  PlanKnown(:final standing) when standing.fromStore => l10n.planRestored,
  PlanKnown() => l10n.planRestoreNone,
  PlanLoading() || PlanUnknown() => null,
};

/// Opens the Plus page to buy, or null where there is nothing to offer: a build
/// whose store cannot sell, and an admin, a 무제한 holder, a paid plan or an
/// unknown plan. Everything that leads to a purchase asks here.
final purchaseOfferProvider = Provider<Future<void> Function(BuildContext)?>((
  ref,
) {
  final plan = ref.watch(planProvider);
  final sells = ref.watch(purchaseStoreProvider).ready;
  return sells && plan is PlanKnown && plan.standing.canBuy
      ? showPlusPage
      : null;
});
