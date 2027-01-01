import 'dart:async';

import 'package:knowno/account/account.dart';
import 'package:knowno/account/src/plan.dart';
import 'package:knowno/account/src/purchase_store.dart';

/// Stands in for the server's plan answer: [read] resolves to [standing], or
/// throws [PlanUnavailable] while [standing] is null; [reads] lists the users
/// it was asked for.
class FakePlanServer implements PlanServer {
  FakePlanServer([
    this.standing = const PlanStanding(
      plan: Plan.free,
      source: PlanSource.none,
      photosUsed: 2,
      photoLimit: 5,
    ),
  ]);

  PlanStanding? standing;
  final reads = <UserId>[];

  /// The events in order, `sync` and `read`, so a test can see which came
  /// first.
  final calls = <String>[];
  var syncs = 0;

  /// Runs as the server syncs, so a test can move its answer with it.
  void Function()? onSync;

  /// While set, a sync answers only once this completes.
  Completer<void>? syncing;

  @override
  Future<void> sync() async {
    syncs++;
    calls.add('sync');
    await syncing?.future;
    onSync?.call();
  }

  /// What [plusLimits] answers.
  int? plusLimit = 100;

  @override
  Future<PlusLimits> plusLimits() async =>
      (photos: plusLimit, pdfMegabytes: null);

  @override
  Future<PlanStanding> read(UserId user) async {
    reads.add(user);
    calls.add('read');
    return standing ?? (throw const PlanUnavailable());
  }
}

/// Stands in for the store behind [PurchaseStore], counting its calls.
/// [packages] is what the offering holds; [purchase] is how [buy]
/// ends, and [onBought] runs as the store takes the payment, before [buy]
/// returns, so a test can move the server's answer with it.
class FakePurchaseStore implements PurchaseStore {
  FakePurchaseStore({this.ready = true});

  @override
  bool ready;

  List<PlusPackage> packages = const [
    PlusPackage(
      period: PlusPeriod.month,
      price: '₩7,900',
      amount: 7900,
      currency: 'KRW',
    ),
    PlusPackage(
      period: PlusPeriod.year,
      price: '₩49,000',
      amount: 49000,
      currency: 'KRW',
    ),
  ];
  var holds = false;
  PurchaseOutcome purchase = const Purchased();

  /// While set, [offer] answers only once this completes.
  Completer<void>? offering;

  /// Holds each [buy] until the test completes it; null holds none.
  Completer<void>? paying;
  RestoreOutcome restoreOutcome = RestoreOutcome.restored;
  Uri? management = Uri.parse('https://apps.apple.com/account/subscriptions');

  /// What [boughtHere] answers, and how [requestRefund] ends.
  PlusStore? soldBy;
  RefundOutcome refund = RefundOutcome.requested;
  var refundsAsked = 0;
  void Function()? onBought;
  void Function()? onRestored;

  /// The users signed in, in order, and the sign-outs.
  final signedInAs = <UserId>[];
  var signOuts = 0;
  var offers = 0;
  final bought = <PlusPackage>[];
  var restores = 0;

  @override
  Future<void> signIn(UserId user) async => signedInAs.add(user);

  @override
  Future<void> signOut() async => signOuts++;

  @override
  Future<List<PlusPackage>> offer() async {
    offers++;
    await offering?.future;
    return packages;
  }

  @override
  Future<PurchaseOutcome> buy(PlusPackage package) async {
    bought.add(package);
    await paying?.future;
    if (purchase is Purchased) onBought?.call();
    return purchase;
  }

  @override
  Future<RestoreOutcome> restore() async {
    restores++;
    if (restoreOutcome == RestoreOutcome.restored) onRestored?.call();
    return restoreOutcome;
  }

  @override
  Future<bool> holdsPlus() async => holds;

  @override
  Future<Uri?> managementUrl() async => management;

  @override
  Future<PlusStore?> boughtHere() async => soldBy;

  /// What [heldPeriod] answers.
  PlusPeriod? period;

  @override
  Future<PlusPeriod?> heldPeriod() async => period;

  @override
  Future<RefundOutcome> requestRefund() async {
    refundsAsked++;
    return refund;
  }
}
