import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/src/account_state.dart';
import 'package:knowno/account/src/config.dart';
import 'package:knowno/account/src/purchase_store.dart';
import 'package:knowno/account/src/revenuecat_store.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

const _ada = UserId('user-a');
const _bo = UserId('user-b');

Package _package(String identifier, {String product = 'plus:monthly'}) =>
    Package(
      identifier,
      PackageType.custom,
      StoreProduct(product, '', '', 7900, '₩7,900', 'KRW'),
      const PresentedOfferingContext('default', null, null),
    );

Offering _offering(List<Package> packages) =>
    Offering('default', '', const {}, packages);

/// RevenueCat's SDK behind its channel: the customer it is named as, and the
/// calls that sell, restore or name one, each with that customer.
class _Sdk {
  _Sdk() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, _answer);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null),
    );
  }

  static const _channel = MethodChannel('purchases_flutter');

  String? customer;

  /// Whether naming a customer fails, as with no connection.
  var offline = false;

  /// The code a purchase fails with, by RevenueCat's numbering.
  String? purchaseError;

  /// The store the customer's 플러스 was bought in; null while there is none.
  String? soldBy;

  /// The store product of the customer's 플러스, and its base plan.
  var product = (id: 'app.knowno.plus.monthly', plan: null as String?);

  /// How a refund request ends, by RevenueCat's numbering, or the code it
  /// fails with.
  Object? refund = 0;
  final calls = <String>[];

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'setupPurchases':
        customer = (call.arguments as Map)['appUserId'] as String?;
      case 'logIn':
        if (offline) throw PlatformException(code: '10');
        customer = (call.arguments as Map)['appUserID'] as String;
        return {'customerInfo': _customerInfo, 'created': false};
      case 'getAppUserID':
        return customer;
      case 'isAnonymous':
        return customer?.startsWith(r'$RCAnonymousID') ?? false;
      case 'logOut':
        customer = r'$RCAnonymousID:1';
        return _customerInfo;
      case 'getOfferings':
        calls.add('offer $customer');
        return {
          'all': {'default': _offer},
          'current': _offer,
        };
      case 'purchasePackage' || 'purchase':
        calls.add('buy $customer');
        throw PlatformException(code: purchaseError ?? '0');
      case 'restorePurchases':
        calls.add('restore $customer');
        return _customerInfo;
      case 'getCustomerInfo':
        final held = {
          if (soldBy case final store?)
            'plus': {
              'identifier': 'plus',
              'isActive': true,
              'willRenew': true,
              'latestPurchaseDate': '2026-12-01T00:00:00Z',
              'originalPurchaseDate': '2026-12-01T00:00:00Z',
              'productIdentifier': product.id,
              'productPlanIdentifier': product.plan,
              'isSandbox': false,
              'store': store,
            },
        };
        return {
          ..._customerInfo,
          'entitlements': {
            'all': held,
            'active': held,
            'verification': 'NOT_REQUESTED',
          },
        };
      case 'beginRefundRequestForEntitlement':
        calls.add('refund ${(call.arguments as Map)['entitlementIdentifier']}');
        if (refund case final String code) throw PlatformException(code: code);
        return refund;
    }
    return null;
  }

  static const _offer = {
    'identifier': 'default',
    'serverDescription': '',
    'metadata': <String, Object?>{},
    'availablePackages': [
      {
        'identifier': r'$rc_monthly',
        'packageType': 'MONTHLY',
        'product': {
          'identifier': 'plus:monthly',
          'description': '',
          'title': '',
          'price': 7900.0,
          'priceString': '₩7,900',
          'currencyCode': 'KRW',
        },
        'presentedOfferingContext': {'offeringIdentifier': 'default'},
      },
    ],
  };

  static const _customerInfo = {
    'entitlements': {
      'all': <String, Object?>{},
      'active': <String, Object?>{},
      'verification': 'NOT_REQUESTED',
    },
    'allPurchaseDates': <String, Object?>{},
    'activeSubscriptions': <String>[],
    'allPurchasedProductIdentifiers': <String>[],
    'nonSubscriptionTransactions': <Object?>[],
    'firstSeen': '2026-12-01T00:00:00Z',
    'originalAppUserId': 'user-a',
    'allExpirationDates': <String, Object?>{},
    'requestDate': '2026-12-01T00:00:00Z',
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the packages the sheet sells', () {
    test(r'are $rc_monthly and $rc_annual of the offering, the month first, whichever store product backs them', () {
      final year = _package(r'$rc_annual', product: 'plus:yearly');
      final month = _package(
        r'$rc_monthly',
        product: 'app.knowno.plus.monthly',
      );

      final sold = plusPackagesOf(
        _offering([year, _package(r'$rc_weekly'), month]),
      );

      expect(sold.keys, [PlusPeriod.month, PlusPeriod.year]);
      expect(sold.values, [same(month), same(year)]);
    });

    test('are none when the offering holds neither or is missing', () {
      expect(plusPackagesOf(_offering([_package(r'$rc_weekly')])), isEmpty);
      expect(plusPackagesOf(null), isEmpty);
    });
  });

  group("the store's customer", () {
    late _Sdk sdk;
    late RevenueCatPurchaseStore store;
    setUp(() {
      sdk = _Sdk();
      store = RevenueCatPurchaseStore('goog_test');
    });

    test(
      'is the signed-in user when a package is offered, bought or restored',
      () async {
        await store.signIn(_ada);
        final offered = await store.offer();
        expect(offered.single.amount, 7900);
        await store.buy(offered.single);
        await store.restore();

        expect(sdk.calls, ['offer user-a', 'buy user-a', 'restore user-a']);
      },
    );

    test('left as the previous user is sold and restored nothing', () async {
      await store.signIn(_ada);
      final offered = await store.offer();
      sdk
        ..offline = true
        ..calls.clear();
      await store.signIn(_bo);

      expect(await store.offer(), isEmpty);
      expect(await store.buy(offered.single), isA<PurchaseFailed>());
      expect(await store.restore(), RestoreOutcome.failed);
      expect(await store.holdsPlus(), isFalse);
      expect(sdk.calls, isEmpty);
    });

    test('left anonymous by a sign-out is sold nothing either', () async {
      await store.signIn(_ada);
      final offered = await store.offer();
      sdk.calls.clear();
      await store.signOut();
      expect(await store.buy(offered.single), isA<PurchaseFailed>());
      sdk.offline = true;
      await store.signIn(_bo);

      expect(sdk.customer, startsWith(r'$RCAnonymousID'));
      expect(await store.offer(), isEmpty);
      expect(sdk.calls, isEmpty);
    });

    test(
      'is named again before the next offer, which then goes to the right user',
      () async {
        await store.signIn(_ada);
        sdk.offline = true;
        await store.signIn(_bo);
        sdk.offline = false;

        expect(await store.offer(), hasLength(1));
        expect(sdk.calls, ['offer user-b']);
      },
    );
  });

  test('a purchase the store account already holds says so, and another failure does not', () async {
    final sdk = _Sdk();
    final store = RevenueCatPurchaseStore('goog_test');
    await store.signIn(_ada);
    final offered = await store.offer();

    for (final (code, outcome) in [
      (
        PurchasesErrorCode.productAlreadyPurchasedError,
        isA<PurchaseAlreadyOwned>(),
      ),
      (
        PurchasesErrorCode.receiptAlreadyInUseError,
        isA<PurchaseAlreadyOwned>(),
      ),
      (PurchasesErrorCode.networkError, isA<PurchaseFailed>()),
    ]) {
      sdk.purchaseError = '${code.index}';
      expect(await store.buy(offered.single), outcome, reason: code.name);
    }
  });

  test('how often 플러스 is paid for is the period of the package sold as its product, and none for another', () async {
    final sdk = _Sdk()..soldBy = 'PLAY_STORE';
    final store = RevenueCatPurchaseStore('goog_test');
    await store.signIn(_ada);
    for (final (product, period) in [
      ((id: 'plus', plan: 'monthly'), PlusPeriod.month),
      ((id: 'plus', plan: 'weekly'), null),
      ((id: 'app.knowno.plus.monthly', plan: null), null),
    ]) {
      sdk.product = product;
      expect(await store.heldPeriod(), period, reason: '$product');
    }
    sdk.soldBy = null;
    expect(await store.heldPeriod(), isNull);
  });

  group('환불', () {
    test(
      "names the device's own store alone as where 플러스 was bought",
      () async {
        final sdk = _Sdk();
        for (final (platform, soldBy, here) in [
          (TargetPlatform.iOS, 'APP_STORE', PlusStore.appStore),
          (TargetPlatform.iOS, 'PLAY_STORE', null),
          (TargetPlatform.android, 'PLAY_STORE', PlusStore.googlePlay),
          (TargetPlatform.android, 'APP_STORE', null),
          (TargetPlatform.iOS, 'PROMOTIONAL', null),
          (TargetPlatform.iOS, null, null),
        ]) {
          sdk.soldBy = soldBy;
          final store = connectPurchases({
            AccountConfigKey.revenueCatAppleKey: 'appl_key',
            AccountConfigKey.revenueCatGoogleKey: 'goog_key',
          }, platform: platform);
          await store.signIn(_ada);
          expect(await store.boughtHere(), here, reason: '$platform $soldBy');
        }
      },
    );

    test('is asked of Apple for plus, and ends as Apple answers', () async {
      final sdk = _Sdk()..soldBy = 'APP_STORE';
      final store = RevenueCatPurchaseStore('appl_test');
      await store.signIn(_ada);
      for (final (answer, outcome) in [
        (0, RefundOutcome.requested),
        (1, RefundOutcome.cancelled),
        (2, RefundOutcome.failed),
        ('10', RefundOutcome.failed),
        (null, RefundOutcome.failed),
      ]) {
        sdk
          ..calls.clear()
          ..refund = answer;
        expect(await store.requestRefund(), outcome, reason: '$answer');
        expect(sdk.calls, ['refund plus']);
      }
    });
  });

  group('구독 관리', () {
    test("opens RevenueCat's page when it gives one", () {
      final fallback = playSubscriptionsUrl;

      expect(
        managementPage('https://apps.apple.com/account/subscriptions', null),
        Uri.parse('https://apps.apple.com/account/subscriptions'),
      );
      expect(
        managementPage(
          'https://play.google.com/store/account/subscriptions',
          fallback,
        ),
        Uri.parse('https://play.google.com/store/account/subscriptions'),
      );
    });

    test("falls back to the store's own page when RevenueCat gives none", () {
      expect(managementPage(null, playSubscriptionsUrl), playSubscriptionsUrl);
      expect(managementPage(null, null), isNull);
    });

    test("names Google Play's subscription page for app.knowno", () {
      expect(
        playSubscriptionsUrl.toString(),
        'https://play.google.com/store/account/subscriptions?package=app.knowno',
      );
    });

    test(
      "is each platform's own store page before RevenueCat answers",
      () async {
        const defines = {
          AccountConfigKey.revenueCatAppleKey: 'appl_key',
          AccountConfigKey.revenueCatGoogleKey: 'goog_key',
        };

        expect(
          await connectPurchases(
            defines,
            platform: TargetPlatform.android,
          ).managementUrl(),
          playSubscriptionsUrl,
        );
        expect(
          await connectPurchases(
            defines,
            platform: TargetPlatform.iOS,
          ).managementUrl(),
          Uri.parse('https://apps.apple.com/account/subscriptions'),
        );
      },
    );
  });
}
