import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/account/src/legal.dart';
import 'package:knowno/account/src/plan.dart';
import 'package:knowno/account/src/plan_controller.dart';
import 'package:knowno/account/src/plus_sheet.dart';
import 'package:knowno/account/src/purchase_store.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/app_list_row.dart';
import 'package:knowno/design/app_sheet.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/theme_choice.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../contrast.dart';
import '../find_glyph.dart';
import '../word_breaks.dart';
import 'fake_account_data.dart';
import 'fake_account_service.dart';
import 'fake_plan.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

const _free = PlanStanding(
  plan: Plan.free,
  source: PlanSource.none,
  photosUsed: 2,
  photoLimit: 5,
);

final _plus = PlanStanding(
  plan: Plan.plus,
  source: PlanSource.store,
  renewsOn: DateTime(2026, 12, 10),
  photosUsed: 12,
  photoLimit: 100,
);

final _plusEnding = PlanStanding(
  plan: Plan.plus,
  source: PlanSource.store,
  endsOn: DateTime(2026, 12, 10),
  photosUsed: 12,
  photoLimit: 100,
);

const _mcpServer = 'https://api.knowno.app/functions/v1/mcp';

const _admin = PlanStanding(plan: Plan.pro, source: PlanSource.admin);
const _unlimited = PlanStanding(plan: Plan.free, source: PlanSource.unlimited);

void main() {
  late FakeAccountService service;
  late FakePlanServer plans;
  late FakePurchaseStore store;
  late List<Uri> opened;

  Future<void> pumpScreen(
    WidgetTester tester, {
    PlanStanding? standing = _free,
    Locale locale = const Locale('en'),
    String? themeMode,
    bool sells = true,
    DateTime? now,
    DateTime Function()? clock,
    void Function()? arrange,
  }) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({'themeMode': ?themeMode});
    final storage = (await tester.runAsync(
      () => SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: themeStorageKeys,
        ),
      ),
    ))!;
    service = FakeAccountService(
      const SignedIn(userId: _ada, email: 'ada@example.com'),
    );
    plans = FakePlanServer(standing);
    store = FakePurchaseStore(ready: sells);
    opened = [];
    arrange?.call();
    await tester.pumpWidget(
      ProviderScope(
        // A second pump in one test starts from nothing.
        key: UniqueKey(),
        overrides: [
          accountServiceProvider.overrideWithValue(service),
          appVersionProvider.overrideWithValue('1.0.0'),
          accountDataProvider.overrideWithValue(FakeAccountData()),
          planServerProvider.overrideWithValue(plans),
          purchaseStoreProvider.overrideWithValue(store),
          planClockProvider.overrideWithValue(
            clock ?? () => now ?? DateTime(2026, 12, 1),
          ),
          themeStorageProvider.overrideWithValue(storage),
          linkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: ref.watch(themeModeProvider),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            // The gate keeps the plan alive from sign-in on.
            home: Consumer(
              builder: (context, ref, _) {
                ref.listen(planProvider, (_, _) {});
                return const AccountScreen(
                  syncStatus: Text('sync status'),
                  studySettings: [AppListRow(title: 'study setting')],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder lock() => findGlyph(AppGlyph.lock);

  testWidgets(
    'on the free plan 내 플랜 comes first with the plan, the photos used of the limit and 플러스 알아보기, in Korean',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));

      double top(Finder finder) => tester.getRect(finder).top;
      final order = [
        shownText('내 플랜'),
        shownText('무료'),
        shownText('사진 2/5장 사용'),
        shownText('플러스 알아보기'),
        shownText('계정'),
        shownText('학습'),
        shownText('AI 연결'),
        shownText('화면'),
      ];
      for (final (index, finder) in order.indexed.skip(1)) {
        expect(finder, findsOneWidget);
        expect(top(order[index - 1]), lessThan(top(finder)));
      }
      expect(shownText('구독 관리'), findsNothing);
      expect(shownText('구매 복원'), findsNothing);
      expect(plans.reads, [_ada], reason: 'asked for the signed-in user');
      expect(store.signedInAs, [_ada], reason: 'the app user id is theirs');
    },
  );

  testWidgets(
    'a paid plan shows the plan and its next renewal with 구독 관리 and 구매 복원, and offers nothing to buy',
    (tester) async {
      await pumpScreen(tester, standing: _plus);

      expect(shownText('Plus'), findsOneWidget);
      expect(shownText('Renews 12/10/2026'), findsOneWidget);
      expect(shownText('12/100 photos used'), findsOneWidget);
      expect(shownText('Manage subscription'), findsOneWidget);
      expect(shownText('Restore purchases'), findsOneWidget);
      expect(shownText('Learn about Plus'), findsNothing);
      expect(lock(), findsNothing);
    },
  );

  testWidgets(
    'a store plan that does not renew shows when it ends beside the photos used, and no renewal',
    (tester) async {
      await pumpScreen(tester, standing: _plusEnding);

      expect(shownText('Available until 12/10/2026'), findsOneWidget);
      expect(shownText('12/100 photos used'), findsOneWidget);
      expect(shownTextContaining('Renews'), findsNothing);
      expect(shownText('Manage subscription'), findsOneWidget);
    },
  );

  testWidgets('a store plan\'s end reads as the web\'s, in Korean', (
    tester,
  ) async {
    await pumpScreen(tester, standing: _plusEnding, locale: const Locale('ko'));

    expect(shownText('2026. 12. 10.까지 쓸 수 있어요'), findsOneWidget);
    expect(shownText('사진 12/100장 사용'), findsOneWidget);
  });

  testWidgets('an admin-given plan with a date shows no end, as the control', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      standing: PlanStanding(
        plan: Plan.plus,
        source: PlanSource.admin,
        endsOn: DateTime(2026, 12, 10),
      ),
    );

    expect(shownText('Plus'), findsOneWidget);
    expect(shownTextContaining('Available until'), findsNothing);
  });

  test('the plan is named 무료, 플러스 and 프로', () {
    final names = <Plan, String>{};
    final l10n = lookupAppLocalizations(const Locale('ko'));
    for (final plan in Plan.values) {
      names[plan] = switch (plan) {
        Plan.free => l10n.planFree,
        Plan.plus => l10n.planPlus,
        Plan.pro => l10n.planPro,
      };
    }
    expect(names.values, ['무료', '플러스', '프로']);
  });

  testWidgets('구독 관리 opens the store page, and says so when none opens', (
    tester,
  ) async {
    await pumpScreen(tester, standing: _plus);

    await tapAndSettle(tester, shownText('Manage subscription'));
    expect(opened, [store.management]);
    expect(
      shownText("Couldn't open the link. Please try again."),
      findsNothing,
    );

    store.management = null;
    await tapAndSettle(tester, shownText('Manage subscription'));
    expect(opened, hasLength(1));
    expect(
      shownText("Couldn't open the link. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets(
    '구매 복원 asks the store, reads the plan again and says it restored; a failed restore says so and reads nothing',
    (tester) async {
      await pumpScreen(tester, standing: _plus);

      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(store.restores, 1);
      expect(plans.reads, hasLength(2), reason: 'refreshed after a restore');
      expect(shownText('Purchases restored'), findsOneWidget);

      store.restoreOutcome = RestoreOutcome.failed;
      await tester.pump(const Duration(seconds: 5));
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(store.restores, 2);
      expect(plans.reads, hasLength(2));
      expect(
        shownText("Couldn't restore purchases. Please try again."),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'a restore that the server answers with 무료 says there was no purchase to restore, not that it restored',
    (tester) async {
      await pumpScreen(tester, standing: _plus);

      store.onRestored = () => plans.standing = _free;
      await tapAndSettle(tester, shownText('Restore purchases'));

      expect(plans.calls, ['read', 'sync', 'read']);
      expect(shownText('No purchases to restore'), findsOneWidget);
      expect(shownText('Purchases restored'), findsNothing);
    },
  );

  testWidgets(
    'a plan bought in the App Store asks Apple for a refund with nothing in between, and says only that it was asked or could not be',
    (tester) async {
      await pumpScreen(
        tester,
        standing: _plus,
        arrange: () => store.soldBy = PlusStore.appStore,
      );
      expect(
        shownText(
          'Cancel in Manage subscription. You can ask Apple for a refund here; Apple decides.',
        ),
        findsOneWidget,
      );

      for (final (outcome, said) in [
        (RefundOutcome.requested, 'Refund requested'),
        (RefundOutcome.cancelled, null),
        (RefundOutcome.failed, "Couldn't ask for a refund. Please try again."),
      ]) {
        store.refundsAsked = 0;
        store.refund = outcome;
        await tapAndSettle(tester, shownText('Ask for a refund'));
        expect(store.refundsAsked, 1);
        expect(
          find.byType(SnackBar),
          said == null ? findsNothing : findsOneWidget,
        );
        if (said != null) expect(shownText(said), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'a plan bought elsewhere is sent to its store, and none but the App Store\'s offers the request',
    (tester) async {
      const play =
          'Cancel in Manage subscription. Google Play payments are refunded within 7 days, even if used: email the order number to sauce@garam.sh.';
      const elsewhere =
          'Cancel or ask for a refund in the store you bought it in.';
      for (final (standing, soldBy, said) in [
        (_plus, PlusStore.googlePlay, play),
        (_plus, null, elsewhere),
        (_free, null, null),
        (_admin, null, null),
      ]) {
        await pumpScreen(
          tester,
          standing: standing,
          arrange: () => store.soldBy = soldBy,
        );
        for (final line in [play, elsewhere]) {
          expect(
            shownText(line),
            line == said ? findsOneWidget : findsNothing,
            reason: '${standing.source} $soldBy',
          );
        }
        expect(shownText('Ask for a refund'), findsNothing);
      }
    },
  );

  testWidgets('a restore whose plan cannot be read says nothing new', (
    tester,
  ) async {
    await pumpScreen(tester, standing: _plus);

    store.onRestored = () => plans.standing = null;
    await tapAndSettle(tester, shownText('Restore purchases'));

    expect(shownText('No purchases to restore'), findsNothing);
    expect(shownText('Purchases restored'), findsNothing);
    expect(shownText("Couldn't load your plan. Tap to try again."), findsOne);
  });

  testWidgets(
    'buying shows the package at the store price, buys it, refreshes the plan and closes on 플러스',
    (tester) async {
      await pumpScreen(tester);
      store.onBought = () => plans.standing = _plus;

      await tapAndSettle(tester, shownText('Learn about Plus'));
      expect(find.byType(AppSheet), findsOneWidget);

      await tapAndSettle(tester, shownText('Start Plus'));

      expect(store.bought.single.period, PlusPeriod.month);
      expect(plans.reads, hasLength(2), reason: 'refreshed after the purchase');
      expect(find.byType(AppSheet), findsNothing);
      expect(shownText('Plus started'), findsOneWidget);
      expect(shownText('Renews 12/10/2026'), findsOneWidget);
      expect(shownText('Learn about Plus'), findsNothing);
      expect(lock(), findsNothing, reason: 'AI 연결 opened with the plan');
    },
  );

  testWidgets(
    'the sheet names the period beside the price, says it renews until cancelled, and links the terms and the privacy policy',
    (tester) async {
      await pumpScreen(tester);

      await tapAndSettle(tester, shownText('Learn about Plus'));

      expect(shownText('₩7,900 per month'), findsOneWidget);
      expect(
        shownText(
          '₩7,900 is charged today, then every month until you cancel.',
        ),
        findsOneWidget,
      );
      expect(
        shownText(
          'Cancel any time under Manage subscription in Settings. Plus stays until the period you paid for ends.',
        ),
        findsOneWidget,
      );
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(AppSheet),
          matching: shownText('Terms of Service'),
        ),
      );
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(AppSheet),
          matching: shownText('Privacy Policy'),
        ),
      );
      expect(opened, [termsOfServiceUrl, privacyPolicyUrl]);
    },
  );

  testWidgets(
    'the sheet says before the buy button that begun use cannot be withdrawn and a refund is asked of the store',
    (tester) async {
      const line =
          "You can't withdraw from the part of Plus that has already begun. Ask for a refund through the store you bought it in.";
      await pumpScreen(tester);

      await tapAndSettle(tester, shownText('Learn about Plus'));

      expect(shownText('Start Plus'), findsOneWidget);
      expect(shownText(line), findsOneWidget);
      expect(
        tester.getTopLeft(shownText(line)).dy,
        lessThan(tester.getTopLeft(shownText('Start Plus')).dy),
        reason: 'shown above the buy button, with no tap to reveal it',
      );
    },
  );

  testWidgets(
    'a free account restores from the sheet: a restore that brings the plan back closes it, one that fails keeps it',
    (tester) async {
      await pumpScreen(tester);
      store.restoreOutcome = RestoreOutcome.failed;

      await tapAndSettle(tester, shownText('Learn about Plus'));
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(store.restores, 1);
      expect(find.byType(AppSheet), findsOneWidget);
      expect(
        shownText("Couldn't restore purchases. Please try again."),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 5));
      store.restoreOutcome = RestoreOutcome.restored;
      store.onRestored = () => plans.standing = _plus;
      await tapAndSettle(tester, shownText('Restore purchases'));

      expect(store.restores, 2);
      expect(find.byType(AppSheet), findsNothing);
      expect(shownText('Purchases restored'), findsOneWidget);
      expect(shownText('Plus'), findsOneWidget);
      expect(store.bought, isEmpty);
    },
  );

  testWidgets(
    'a free account whose restore leaves the plan 무료 keeps the sheet and says there was no purchase to restore',
    (tester) async {
      await pumpScreen(tester);

      await tapAndSettle(tester, shownText('Learn about Plus'));
      await tapAndSettle(tester, shownText('Restore purchases'));

      expect(store.restores, 1);
      expect(find.byType(AppSheet), findsOneWidget);
      expect(shownText('No purchases to restore'), findsOneWidget);
      expect(shownText('Purchases restored'), findsNothing);
    },
  );

  /// Opens 설정 again over the one shown.
  Future<void> openAgain(WidgetTester tester) async {
    unawaited(
      Navigator.of(tester.element(find.byType(AccountScreen).last)).push(
        MaterialPageRoute<void>(
          builder: (_) => const AccountScreen(
            syncStatus: Text('sync status'),
            studySettings: [AppListRow(title: 'study setting')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'opening 설정 on a store plan has the server sync, so a refund whose notice never came ends it; 무료 and an admin-given plan do not',
    (tester) async {
      await pumpScreen(tester, standing: _plus);
      expect(plans.calls, ['read'], reason: 'the first read, at sign-in');
      plans.onSync = () => plans.standing = _free;
      await openAgain(tester);
      expect(plans.calls, ['read', 'read', 'sync', 'read']);
      expect(shownText('Free'), findsOneWidget);

      for (final standing in [_free, _admin]) {
        await pumpScreen(tester, standing: standing);
        await openAgain(tester);
        expect(plans.calls, ['read', 'read'], reason: '${standing.source}');
      }
    },
  );

  testWidgets(
    'opening 설정 over and over syncs once in 3 minutes, a purchase or a restore counting as one',
    (tester) async {
      var now = DateTime(2026, 12, 1);
      await pumpScreen(tester, standing: _plus, clock: () => now);
      for (var opened = 0; opened < 5; opened++) {
        await openAgain(tester);
      }
      expect(plans.syncs, 1);

      now = now.add(syncOnOpenEvery);
      await openAgain(tester);
      expect(plans.syncs, 2);

      now = now.add(syncOnOpenEvery);
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(plans.syncs, 3);
      await openAgain(tester);
      expect(plans.syncs, 3);
    },
  );

  testWidgets(
    'a sync that does not answer leaves 설정 open with the plan the server read, and its rows at work',
    (tester) async {
      await pumpScreen(tester, standing: _plus);
      final hangs = plans.syncing = Completer<void>();
      await openAgain(tester);

      expect(plans.calls, ['read', 'read', 'sync']);
      expect(shownText('Plus'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tapAndSettle(tester, shownText('Manage subscription'));
      expect(opened, hasLength(1));

      hangs.complete();
      await tester.pumpAndSettle();
      expect(plans.calls.last, 'read');
    },
  );

  testWidgets('opening 설정 again reads the plan again', (tester) async {
    await pumpScreen(tester);
    expect(shownText('Learn about Plus'), findsOneWidget);
    expect(plans.reads, hasLength(1));

    plans.standing = _plus;
    await openAgain(tester);

    expect(plans.reads, hasLength(3), reason: 'on each side of a sync');
    expect(shownText('Learn about Plus'), findsNothing);
    expect(lock(), findsNothing);
  });

  testWidgets(
    'a purchase that ends after the sheet was left is said where the user is, and a cancelled one says nothing',
    (tester) async {
      for (final (outcome, said) in [
        (const Purchased(), findsOneWidget),
        (const PurchaseCancelled(), findsNothing),
      ]) {
        await pumpScreen(tester);
        store
          ..purchase = outcome
          ..paying = Completer();
        plans.onSync = () => plans.standing = _plus;
        await tapAndSettle(tester, shownText('Learn about Plus'));
        await tester.tap(shownText('Start Plus'));
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(PlusSheet), findsNothing);

        store.paying!.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(shownText('Plus started'), said);
        expect(find.byType(AccountScreen), findsOneWidget);
      }
    },
  );

  testWidgets(
    'a purchase and a restore each ask the server to sync before the plan is read; a cancelled purchase asks nothing',
    (tester) async {
      await pumpScreen(tester);
      expect(plans.calls, ['read']);

      store.purchase = const PurchaseCancelled();
      await tapAndSettle(tester, shownText('Learn about Plus'));
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(plans.syncs, 0, reason: 'nothing was bought');

      store.purchase = const Purchased();
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(plans.calls, ['read', 'sync', 'read']);

      await tester.pump(const Duration(seconds: 5));
      await tapAndSettle(tester, shownText('Learn about Plus'));
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(plans.calls, ['read', 'sync', 'read', 'sync', 'read']);
    },
  );

  testWidgets(
    'a purchase the server does not show yet says it may take a moment, and the plan stays as it was',
    (tester) async {
      await pumpScreen(tester);

      await tapAndSettle(tester, shownText('Learn about Plus'));
      await tapAndSettle(tester, shownText('Start Plus'));

      expect(
        shownText('Payment complete. Your plan may take a moment to update.'),
        findsOneWidget,
      );
      expect(shownText('Free'), findsOneWidget);
    },
  );

  testWidgets(
    'more photos read than the plan allows, as after 플러스 ended, are said to be used up',
    (tester) async {
      PlanStanding used(int photos) => PlanStanding(
        plan: Plan.free,
        source: PlanSource.none,
        photosUsed: photos,
        photoLimit: 1,
      );
      await pumpScreen(tester, standing: used(30), locale: const Locale('ko'));
      expect(shownText('사진 1장을 다 썼어요'), findsOneWidget);

      await pumpScreen(tester, standing: used(1), locale: const Locale('ko'));
      expect(shownText('사진 1/1장 사용'), findsOneWidget, reason: 'control');
    },
  );

  testWidgets(
    'the sheet offers a month and a year, the month chosen; choosing the year says what it comes to and buys it, in Korean',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));
      store.onBought = () => plans.standing = _plus;
      await tapAndSettle(tester, shownText('플러스 알아보기'));

      expect(shownText('월 ₩7,900'), findsOneWidget);
      expect(shownText('연 ₩49,000 · 한 달 약 4,080원'), findsOneWidget);
      const monthly = '오늘 ₩7,900이 결제되고, 해지하기 전까지 매달 자동으로 갱신돼요.';
      const yearly = '오늘 ₩49,000이 결제되고, 해지하기 전까지 매년 자동으로 갱신돼요.';
      expect(shownText(monthly), findsOneWidget);
      expect(shownText(yearly), findsNothing);

      await tapAndSettle(tester, shownText('연간'));
      expect(shownText(yearly), findsOneWidget);
      expect(shownText(monthly), findsNothing);

      await tapAndSettle(tester, shownText('플러스 시작하기'));
      expect(store.bought.single.period, PlusPeriod.year);
    },
  );

  test('a year in won comes to its month with what is under 10 won dropped, and one in another currency to none', () {
    int? perMonth(PlusPeriod period, double amount, String currency) =>
        PlusPackage(
          period: period,
          price: '',
          amount: amount,
          currency: currency,
        ).wonPerMonth;

    expect(perMonth(PlusPeriod.year, 49000, 'KRW'), 4080);
    expect(perMonth(PlusPeriod.year, 48000, 'KRW'), 4000);
    expect(perMonth(PlusPeriod.year, 39.99, 'USD'), isNull);
    expect(perMonth(PlusPeriod.month, 7900, 'KRW'), isNull);
  });

  testWidgets('a store with the year alone offers it, chosen', (tester) async {
    await pumpScreen(tester);
    store.packages = [store.packages.last];

    await tapAndSettle(tester, shownText('Learn about Plus'));
    expect(shownText('Monthly'), findsNothing);
    await tapAndSettle(tester, shownText('Start Plus'));

    expect(store.bought.single.period, PlusPeriod.year);
  });

  testWidgets(
    'a subscription the store account already holds says that a restore moves it, and the restore does',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));
      store.purchase = const PurchaseAlreadyOwned();
      store.onRestored = () => plans.standing = _plus;
      await tapAndSettle(tester, shownText('플러스 알아보기'));
      await tapAndSettle(tester, shownText('플러스 시작하기'));

      expect(
        shownText(
          '이 스토어 계정에 이미 구독이 있어요. 구매 복원을 누르면 이 계정으로 옮겨지고, 쓰던 계정에서는 꺼져요.',
        ),
        findsOneWidget,
      );
      await tapAndSettle(tester, shownText('구매 복원'));
      expect(find.byType(AppSheet), findsNothing);
      expect(shownText('플러스'), findsOneWidget);
    },
  );

  testWidgets(
    'a free account the store says holds 플러스 has the server sync, once, and shows what it then answers',
    (tester) async {
      await pumpScreen(
        tester,
        arrange: () {
          store.holds = true;
          plans.onSync = () => plans.standing = _plus;
        },
      );
      expect(plans.calls, ['read', 'sync', 'read']);
      expect(shownText('Plus'), findsOneWidget);

      await pumpScreen(tester, arrange: () => store.holds = true);
      expect(plans.calls, [
        'read',
        'sync',
        'read',
      ], reason: 'a server that still answers 무료 decides, and is asked once');
      expect(shownText('Free'), findsOneWidget);
    },
  );

  testWidgets(
    'a store plan whose renewal is past has the server sync; one before it, and one that only ends, do not',
    (tester) async {
      final after = DateTime(2026, 12, 10, 1);
      await pumpScreen(tester, standing: _plus, now: after);
      expect(plans.calls, ['read', 'sync', 'read']);

      await pumpScreen(tester, standing: _plus);
      expect(plans.calls, ['read']);
      await pumpScreen(tester, standing: _plusEnding, now: after);
      expect(plans.calls, ['read']);
    },
  );

  testWidgets(
    'cancelling keeps the sheet and says nothing; a payment on hold and a failure say so and keep the sheet and its button',
    (tester) async {
      await pumpScreen(tester);
      await tapAndSettle(tester, shownText('Learn about Plus'));

      store.purchase = const PurchaseCancelled();
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(find.byType(AppSheet), findsOneWidget);
      expect(shownText('Start Plus'), findsOneWidget);
      expect(shownText('Plus started'), findsNothing);
      expect(
        shownText("Couldn't complete the payment. Please try again."),
        findsNothing,
      );

      store.purchase = const PurchasePending();
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(
        shownText(
          'Waiting for the payment to be approved. Your plan changes when it is.',
        ),
        findsOneWidget,
      );
      expect(shownText('Start Plus'), findsOneWidget);

      store.purchase = const PurchaseFailed();
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(
        shownText("Couldn't complete the payment. Please try again."),
        findsOneWidget,
      );
      expect(shownText('Start Plus'), findsOneWidget);
      expect(plans.reads, hasLength(1), reason: 'nothing bought, nothing read');
      expect(store.bought, hasLength(3));
    },
  );

  testWidgets(
    'with no store key the sheet says purchases are not ready and sells nothing',
    (tester) async {
      await pumpScreen(tester);
      store.ready = false;

      await tapAndSettle(tester, shownText('Learn about Plus'));

      expect(
        shownText("Purchases aren't ready yet. Please check back soon."),
        findsOneWidget,
      );
      expect(shownText('Start Plus'), findsNothing);
      expect(store.offers, 0);
    },
  );

  testWidgets(
    'with no store key a free account keeps its plan and photos used, and is shown no 플러스 알아보기, no AI 연결 and no offer at the limit',
    (tester) async {
      await pumpScreen(tester, sells: false);

      expect(shownText('2/5 photos used'), findsOneWidget);
      expect(shownText('Learn about Plus'), findsNothing);
      expect(shownText('AI connection'), findsNothing);
      expect(shownText('Claude'), findsNothing);
      expect(shownText(_mcpServer), findsNothing);
      expect(lock(), findsNothing);
      expect(
        ProviderScope.containerOf(tester.element(find.byType(AccountScreen)))
            .read(purchaseOfferProvider),
        isNull,
      );
    },
  );

  testWidgets('with no store key a paid plan\'s screen is unchanged', (
    tester,
  ) async {
    await pumpScreen(tester, standing: _plus, sells: false);

    expect(shownText('Manage subscription'), findsOneWidget);
    expect(shownText('Restore purchases'), findsOneWidget);
    expect(shownText(_mcpServer), findsOneWidget);
  });

  testWidgets('with no store key a plan held without buying keeps AI 연결', (
    tester,
  ) async {
    for (final standing in [_admin, _unlimited]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpScreen(tester, standing: standing, sells: false);

      expect(shownText(_mcpServer), findsOneWidget, reason: '$standing');
      expect(findGlyph(AppGlyph.lock), findsNothing, reason: '$standing');
      expect(shownText('Learn about Plus'), findsNothing, reason: '$standing');
    }
  });

  testWidgets('a store with no package to sell says it cannot be bought now', (
    tester,
  ) async {
    await pumpScreen(tester);
    store.packages = const [];

    await tapAndSettle(tester, shownText('Learn about Plus'));

    expect(
      shownText("You can't buy right now. Please try again in a moment."),
      findsOneWidget,
    );
    expect(shownText('Start Plus'), findsNothing);
    expect(
      find.textContaining("You can't withdraw from the part of Plus"),
      findsNothing,
      reason: 'the control: no package, no line',
    );
  });

  for (final (name, standing) in [
    ('an admin', _admin),
    ('a 무제한 holder', _unlimited),
  ]) {
    testWidgets(
      '$name is never offered a purchase and never locked, and the sheet cannot be opened',
      (tester) async {
        await pumpScreen(tester, standing: standing);

        expect(shownText('Learn about Plus'), findsNothing);
        expect(shownText('Manage subscription'), findsNothing);
        expect(shownText('Restore purchases'), findsNothing);
        expect(lock(), findsNothing);
        expect(shownText(_mcpServer), findsOneWidget);
        await tapAndSettle(tester, shownText('Claude'));
        expect(find.byType(AppSheet), findsNothing);
        expect(
          ProviderScope.containerOf(tester.element(find.byType(AccountScreen)))
              .read(purchaseOfferProvider),
          isNull,
        );
      },
    );
  }

  testWidgets(
    'on the free plan AI 연결 is one locked row that opens the purchase sheet, with no address and no way to connect',
    (tester) async {
      await pumpScreen(tester);

      expect(shownText('AI connection'), findsOneWidget);
      expect(lock(), findsOneWidget);
      for (final open in [_mcpServer, 'Server address', 'Claude', 'ChatGPT']) {
        expect(shownText(open), findsNothing, reason: open);
      }
      expect(
        shownTextContaining('can read, add, change and delete'),
        findsNothing,
      );
      await tapAndSettle(tester, shownText('Available with Plus'));
      expect(find.byType(PlusSheet), findsOneWidget);
    },
  );

  testWidgets(
    'for a paid user AI 연결 is open, with the address, how to add Claude and ChatGPT and what a connection may do, and no tap opens the sheet',
    (tester) async {
      await pumpScreen(tester, standing: _plus);

      expect(shownText('AI connection'), findsOneWidget);
      expect(shownText(_mcpServer), findsOneWidget);
      expect(shownText('Claude'), findsOneWidget);
      expect(shownText('ChatGPT'), findsOneWidget);
      expect(
        shownTextContaining('can read, add, change and delete'),
        findsOneWidget,
      );
      await tapAndSettle(tester, shownText('Claude'));
      expect(find.byType(PlusSheet), findsNothing);

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tapAndSettle(tester, shownText(_mcpServer));
      expect(copied, _mcpServer);
      expect(shownText('Server address copied'), findsOneWidget);
    },
  );

  testWidgets(
    'a plan the server cannot answer offers nothing and locks nothing, and retrying reads it',
    (tester) async {
      await pumpScreen(tester, standing: null);

      expect(
        shownText("Couldn't load your plan. Tap to try again."),
        findsOneWidget,
      );
      expect(shownText('Learn about Plus'), findsNothing);
      expect(lock(), findsNothing);

      plans.standing = _free;
      await tapAndSettle(
        tester,
        shownText("Couldn't load your plan. Tap to try again."),
      );
      expect(shownText('Free'), findsOneWidget);
      expect(shownText('Learn about Plus'), findsOneWidget);
      expect(lock(), findsOneWidget);
    },
  );

  testWidgets('signing out forgets the store customer and reads nothing more', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(store.signOuts, 0);

    await service.signOut();
    await tester.pumpAndSettle();

    expect(store.signOuts, 1);
    expect(shownText('내 플랜'), findsNothing);
    expect(plans.reads, [_ada]);
  });

  for (final mode in ['light', 'dark']) {
    testWidgets(
      'in the $mode theme the plan card, the locked AI 연결 and the purchase sheet meet the tap target and contrast guidelines',
      (tester) async {
        await pumpScreen(tester, themeMode: mode);
        Future<void> meetsGuidelines() async {
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);
        }

        await meetsGuidelines();
        await tapAndSettle(tester, shownText('Learn about Plus'));
        await meetsGuidelines();
      },
    );

    testWidgets(
      'in the $mode theme a paid plan card meets the tap target and contrast guidelines',
      (tester) async {
        await pumpScreen(tester, standing: _plus, themeMode: mode);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expectScreenTextReadable(tester);
      },
    );
  }
}
