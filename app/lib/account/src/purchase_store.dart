import 'account_state.dart';

/// How long one payment of a package covers.
enum PlusPeriod { month, year }

/// A package the Plus page sells, with the price the store gives.
final class PlusPackage {
  const PlusPackage({
    required this.period,
    required this.price,
    required this.amount,
    required this.currency,
  });

  final PlusPeriod period;

  /// The store's own price text, in the user's currency.
  final String price;

  /// The price as a number of [currency], an ISO 4217 code.
  final double amount;
  final String currency;

  /// What a year's price comes to per month, in won with what is under 10
  /// dropped; null for a month's price and for another currency.
  int? get wonPerMonth => period == PlusPeriod.year && currency == 'KRW'
      ? amount ~/ 120 * 10
      : null;
}

/// How a purchase ended.
sealed class PurchaseOutcome {
  const PurchaseOutcome();
}

/// The store took the payment.
final class Purchased extends PurchaseOutcome {
  const Purchased();
}

/// The user closed the store's sheet.
final class PurchaseCancelled extends PurchaseOutcome {
  const PurchaseCancelled();
}

/// The store holds the payment for approval, as a family's or a bank's.
final class PurchasePending extends PurchaseOutcome {
  const PurchasePending();
}

/// The store account already holds the subscription, which a restore finds.
final class PurchaseAlreadyOwned extends PurchaseOutcome {
  const PurchaseAlreadyOwned();
}

/// The purchase failed.
final class PurchaseFailed extends PurchaseOutcome {
  const PurchaseFailed();
}

/// How a restore ended.
enum RestoreOutcome { restored, failed }

/// The store of the device 플러스 was bought in.
enum PlusStore { appStore, googlePlay }

/// How asking for a refund ended: the store took the request, which it then
/// decides, the user left the store's sheet, or no request could be made.
enum RefundOutcome { requested, cancelled, failed }

/// The store the app buys through, behind the app's own interface so no test
/// meets the real SDK.
abstract interface class PurchaseStore {
  /// Whether this build can sell anything: the SDK has its key.
  bool get ready;

  /// Names the store's customer as [user], configuring the SDK on the first
  /// call. Never throws; while the customer is not named as [user], nothing is
  /// sold or restored, and each call names it again first.
  Future<void> signIn(UserId user);

  /// Forgets the customer. Never throws.
  Future<void> signOut();

  /// The default offering's packages, a month's before a year's, or none when
  /// the store has none to sell or cannot be reached.
  Future<List<PlusPackage>> offer();

  /// Buys [package].
  Future<PurchaseOutcome> buy(PlusPackage package);

  /// Asks the store for the purchases this store account made.
  Future<RestoreOutcome> restore();

  /// Whether the store says the signed-in user holds 플러스. It opens nothing:
  /// it only says that the server, which decides the plan, may be behind.
  /// Never throws.
  Future<bool> holdsPlus();

  /// Where the store manages the subscription, or null when it names none.
  Future<Uri?> managementUrl();

  /// The device's store, where the signed-in user's 플러스 was bought in it;
  /// null where it was bought in another, or it is not known. Never throws.
  Future<PlusStore?> boughtHere();

  /// How often the signed-in user's 플러스 is paid for; null where it is not one
  /// of the packages this store sells, or not known. Never throws.
  Future<PlusPeriod?> heldPeriod();

  /// Opens the App Store's own sheet to ask for a refund of 플러스, bought
  /// there. Never throws.
  Future<RefundOutcome> requestRefund();
}

/// The store of a build without a RevenueCat key: it sells nothing, and the
/// purchase entry points say so.
final class UnavailablePurchaseStore implements PurchaseStore {
  const UnavailablePurchaseStore();

  @override
  bool get ready => false;

  @override
  Future<void> signIn(UserId user) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<List<PlusPackage>> offer() async => const [];

  @override
  Future<PurchaseOutcome> buy(PlusPackage package) async =>
      const PurchaseFailed();

  @override
  Future<RestoreOutcome> restore() async => RestoreOutcome.failed;

  @override
  Future<bool> holdsPlus() async => false;

  @override
  Future<Uri?> managementUrl() async => null;

  @override
  Future<PlusStore?> boughtHere() async => null;

  @override
  Future<PlusPeriod?> heldPeriod() async => null;

  @override
  Future<RefundOutcome> requestRefund() async => RefundOutcome.failed;
}
