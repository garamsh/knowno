import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'account_state.dart';
import 'config.dart';
import 'purchase_store.dart';

/// The packages the Plus page sells, by RevenueCat's identifiers, and the
/// entitlement each gives.
const plusPackageIds = {
  PlusPeriod.month: r'$rc_monthly',
  PlusPeriod.year: r'$rc_annual',
};
const _plusEntitlement = 'plus';

/// Google Play's page of the subscriptions of the signed-in Play account,
/// opened for this app when RevenueCat names no management page.
final playSubscriptionsUrl = Uri.https(
  'play.google.com',
  '/store/account/subscriptions',
  {'package': 'app.knowno'},
);

/// The App Store's page of the subscriptions of the signed-in Apple account,
/// opened when RevenueCat names no management page.
final appStoreSubscriptionsUrl = Uri.https(
  'apps.apple.com',
  '/account/subscriptions',
);

/// The packages of the plus subscription in [offering] under
/// [plusPackageIds], in their order. No store product id is read: RevenueCat
/// maps a package to each store's product.
Map<PlusPeriod, Package> plusPackagesOf(Offering? offering) => {
  for (final MapEntry(key: period, value: id) in plusPackageIds.entries)
    period: ?offering?.getPackage(id),
};

/// The page that manages the subscription: RevenueCat's when it gives one,
/// else the store's own [fallback].
Uri? managementPage(String? fromRevenueCat, Uri? fallback) =>
    (fromRevenueCat == null ? null : Uri.tryParse(fromRevenueCat)) ?? fallback;

/// [PurchaseStore] over RevenueCat's `purchases_flutter`, keyed by the public
/// SDK key of the platform. The app user id is the Supabase user id.
final class RevenueCatPurchaseStore implements PurchaseStore {
  RevenueCatPurchaseStore(
    this._apiKey, {
    this.managementFallback,
    this.platform,
  });

  final String _apiKey;

  /// The store's own management page, for when RevenueCat names none.
  final Uri? managementFallback;

  /// The device's platform, which names its store.
  final TargetPlatform? platform;
  UserId? _user;
  var _configured = false;
  var _packages = const <PlusPeriod, Package>{};

  @override
  bool get ready => true;

  @override
  Future<void> signIn(UserId user) async {
    _user = user;
    await _named();
  }

  /// Whether the store's customer is the signed-in user, naming it first when
  /// it is not: a sale or a restore under another name gives that one the plan.
  Future<bool> _named() async {
    final user = _user;
    if (user == null) return false;
    try {
      if (!_configured) {
        await Purchases.configure(
          PurchasesConfiguration(_apiKey)..appUserID = user.value,
        );
        _configured = true;
      } else if (await Purchases.appUserID != user.value) {
        await Purchases.logIn(user.value);
      }
      return await Purchases.appUserID == user.value && _user == user;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    _user = null;
    if (!_configured) return;
    try {
      if (!await Purchases.isAnonymous) await Purchases.logOut();
    } on PlatformException {
      // A later sign-in names its own user.
    }
  }

  @override
  Future<List<PlusPackage>> offer() async {
    if (!await _named()) return const [];
    try {
      _packages = plusPackagesOf((await Purchases.getOfferings()).current);
      return [
        for (final MapEntry(key: period, value: package) in _packages.entries)
          PlusPackage(
            period: period,
            price: package.storeProduct.priceString,
            amount: package.storeProduct.price,
            currency: package.storeProduct.currencyCode,
          ),
      ];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<PurchaseOutcome> buy(PlusPackage package) async {
    final bought = _packages[package.period];
    if (bought == null || !await _named()) return const PurchaseFailed();
    try {
      await Purchases.purchase(PurchaseParams.package(bought));
      return const Purchased();
    } on PlatformException catch (error) {
      return switch (PurchasesErrorHelper.getErrorCode(error)) {
        PurchasesErrorCode.purchaseCancelledError => const PurchaseCancelled(),
        PurchasesErrorCode.paymentPendingError => const PurchasePending(),
        PurchasesErrorCode.productAlreadyPurchasedError ||
        PurchasesErrorCode.receiptAlreadyInUseError =>
          const PurchaseAlreadyOwned(),
        _ => const PurchaseFailed(),
      };
    }
  }

  @override
  Future<RestoreOutcome> restore() async {
    if (!await _named()) return RestoreOutcome.failed;
    try {
      await Purchases.restorePurchases();
      return RestoreOutcome.restored;
    } on PlatformException {
      return RestoreOutcome.failed;
    }
  }

  @override
  Future<bool> holdsPlus() async => await _heldPlus() != null;

  /// The 플러스 the store says the signed-in user holds, or null for none, or
  /// where it cannot say.
  Future<EntitlementInfo?> _heldPlus() async {
    if (!await _named()) return null;
    try {
      final customer = await Purchases.getCustomerInfo();
      return customer.entitlements.active[_plusEntitlement];
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<PlusStore?> boughtHere() async {
    final store = (await _heldPlus())?.store;
    return switch (platform) {
      TargetPlatform.iOS when store == Store.appStore => PlusStore.appStore,
      TargetPlatform.android when store == Store.playStore =>
        PlusStore.googlePlay,
      _ => null,
    };
  }

  @override
  Future<PlusPeriod?> heldPeriod() async {
    final held = await _heldPlus();
    if (held == null) return null;
    if (_packages.isEmpty) await offer();
    // A package's product is a store product, and on Google Play its base plan
    // after a colon, which the entitlement names apart.
    final product = switch (held.productPlanIdentifier) {
      null => held.productIdentifier,
      final plan => '${held.productIdentifier}:$plan',
    };
    for (final MapEntry(key: period, value: package) in _packages.entries) {
      if (package.storeProduct.identifier == product) return period;
    }
    return null;
  }

  @override
  Future<RefundOutcome> requestRefund() async {
    final held = await _heldPlus();
    if (held == null) return RefundOutcome.failed;
    try {
      return switch (await Purchases.beginRefundRequestForEntitlement(held)) {
        RefundRequestStatus.success => RefundOutcome.requested,
        RefundRequestStatus.userCancelled => RefundOutcome.cancelled,
        RefundRequestStatus.error => RefundOutcome.failed,
      };
    } on PlatformException {
      return RefundOutcome.failed;
    } on UnsupportedPlatformException {
      return RefundOutcome.failed;
    }
  }

  @override
  Future<Uri?> managementUrl() async {
    if (!await _named()) return managementFallback;
    try {
      final url = (await Purchases.getCustomerInfo()).managementURL;
      return managementPage(url, managementFallback);
    } on PlatformException {
      return managementFallback;
    }
  }
}

/// The store this build buys through: RevenueCat with the public key of the
/// platform in [defines], or one that sells nothing where the key is empty or
/// the platform has no store.
PurchaseStore connectPurchases(
  Map<String, String> defines, {
  TargetPlatform? platform,
}) {
  final (key, fallback) = switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.iOS => (
      defines[AccountConfigKey.revenueCatAppleKey],
      appStoreSubscriptionsUrl,
    ),
    TargetPlatform.android => (
      defines[AccountConfigKey.revenueCatGoogleKey],
      playSubscriptionsUrl,
    ),
    _ => (null, null),
  };
  final trimmed = key?.trim();
  return trimmed == null || trimmed.isEmpty
      ? const UnavailablePurchaseStore()
      : RevenueCatPurchaseStore(
          trimmed,
          managementFallback: fallback,
          platform: platform ?? defaultTargetPlatform,
        );
}
