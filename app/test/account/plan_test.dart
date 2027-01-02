import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/account/src/legal.dart';
import 'package:knowno/account/src/plan.dart';
import 'package:knowno/account/src/plan_controller.dart';
import 'package:knowno/account/src/plus_page.dart';
import 'package:knowno/account/src/purchase_store.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/settings_list.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/theme_choice.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../app_fonts.dart';
import '../contrast.dart';
import '../word_breaks.dart';
import 'fake_account_data.dart';
import 'fake_ai_connections.dart';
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

const _admin = PlanStanding(plan: Plan.pro, source: PlanSource.admin);
const _unlimited = PlanStanding(plan: Plan.free, source: PlanSource.unlimited);

void main() {
  late FakeAccountService service;
  late FakePlanServer plans;
  late FakePurchaseStore store;
  late FakeAiConnections ai;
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
    ai = FakeAiConnections();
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
          aiConnectionsServerProvider.overrideWithValue(ai),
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
                return AccountScreen(
                  syncSummary: const Text('sync summary'),
                  syncRow: const SettingsRow(title: 'sync row'),
                  studyRows: (_) => const [],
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

  /// AI 연결's value on the free plan.
  Finder lock() => shownText('Plus only');

  /// Taps 설정's 내 플랜, which opens the Plus page for whoever is offered it
  /// and 내 플랜 for everyone else.
  Future<void> openPlan(WidgetTester tester, {String row = 'My plan'}) =>
      tapAndSettle(tester, shownText(row));

  Future<void> openAi(WidgetTester tester) =>
      tapAndSettle(tester, shownText('AI connection'));

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'on the free plan 내 플랜 says 무료 and opens the Plus page, which has the photos used of the limit, in Korean',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));

      expect(shownText('무료'), findsOneWidget);
      await openPlan(tester, row: '내 플랜');

      expect(find.byType(PlusPage), findsOneWidget);
      expect(shownText('사진 2/5장 사용'), findsOneWidget);
      expect(shownText('구독 관리'), findsNothing);
      expect(shownText('구매 복원'), findsOneWidget, reason: 'restores there');
      expect(plans.reads, [_ada, _ada], reason: 'at sign-in and as it opens');
      expect(store.signedInAs, [_ada], reason: 'the app user id is theirs');
    },
  );

  testWidgets(
    'a paid plan\'s 내 플랜 has the plan, the photos and the next renewal with 구독 관리 and 구매 복원, and offers nothing to buy, in Korean',
    (tester) async {
      await pumpScreen(tester, standing: _plus, locale: const Locale('ko'));
      expect(shownText('플러스'), findsOneWidget);
      expect(lock(), findsNothing);

      await openPlan(tester, row: '내 플랜');

      for (final words in [
        '플랜',
        '플러스',
        '이번 달 사진',
        '12/100장',
        '다음 갱신',
        '2026년 12월 10일',
        '구독 관리',
        '구매 복원',
      ]) {
        expect(shownText(words), findsOneWidget, reason: words);
      }
      expect(find.byType(PlusPage), findsNothing);
      expect(shownText('플러스 시작하기'), findsNothing);
    },
  );

  testWidgets(
    'a store plan that does not renew shows when it ends beside the photos used, and no renewal',
    (tester) async {
      await pumpScreen(tester, standing: _plusEnding);
      await openPlan(tester);

      expect(shownText('Until December 10, 2026'), findsOneWidget);
      expect(shownText('12/100'), findsOneWidget);
      expect(shownText('Next renewal'), findsNothing);
      expect(shownText('Manage subscription'), findsOneWidget);
    },
  );

  testWidgets(
    'a limit counted by the day says 오늘 사진, and the month\'s is the control',
    (tester) async {
      const byDay = PlanStanding(
        plan: Plan.pro,
        source: PlanSource.admin,
        photosUsed: 3,
        photoLimit: 9,
        photosByMonth: false,
      );
      await pumpScreen(tester, standing: byDay, locale: const Locale('ko'));
      await openPlan(tester, row: '내 플랜');

      expect(shownText('오늘 사진'), findsOneWidget);
      expect(shownText('3/9장'), findsOneWidget);
      expect(shownText('이번 달 사진'), findsNothing);
    },
  );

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

    await openPlan(tester);
    expect(shownText('Plus'), findsOneWidget);
    expect(shownTextContaining('Until'), findsNothing);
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
    await openPlan(tester);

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
      await openPlan(tester);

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
      await openPlan(tester);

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
      await openPlan(tester);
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
          'Cancel in Manage subscription. You may be refunded even with time left.\nFor a refund, send your order number to sauce@garam.sh. Refunds says when you can get one.';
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
        await openPlan(tester);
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
    await openPlan(tester);

    store.onRestored = () => plans.standing = null;
    await tapAndSettle(tester, shownText('Restore purchases'));

    expect(shownText('No purchases to restore'), findsNothing);
    expect(shownText('Purchases restored'), findsNothing);
    expect(shownText('Could not load'), findsOne);
  });

  testWidgets(
    'buying shows the package at the store price, buys it, refreshes the plan and closes on 플러스',
    (tester) async {
      await pumpScreen(tester);
      store.onBought = () => plans.standing = _plus;

      await openPlan(tester);
      expect(find.byType(PlusPage), findsOneWidget);

      await tapAndSettle(tester, shownText('Start Plus'));

      expect(store.bought.single.period, PlusPeriod.month);
      expect(plans.reads, hasLength(3), reason: 'refreshed after the purchase');
      expect(find.byType(PlusPage), findsNothing);
      expect(shownText('Plus started'), findsOneWidget);
      expect(shownText('Plus'), findsOneWidget);
      expect(lock(), findsNothing, reason: 'AI 연결 opened with the plan');
    },
  );

  testWidgets(
    'a free account restores from the page: a restore that brings the plan back closes it, one that fails keeps it',
    (tester) async {
      await pumpScreen(tester);
      store.restoreOutcome = RestoreOutcome.failed;

      await openPlan(tester);
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(store.restores, 1);
      expect(find.byType(PlusPage), findsOneWidget);
      expect(
        shownText("Couldn't restore purchases. Please try again."),
        findsOneWidget,
      );

      // The notice leaves the link it was over.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      store.restoreOutcome = RestoreOutcome.restored;
      store.onRestored = () => plans.standing = _plus;
      await tapAndSettle(tester, shownText('Restore purchases'));

      expect(store.restores, 2);
      expect(find.byType(PlusPage), findsNothing);
      expect(shownText('Purchases restored'), findsOneWidget);
      expect(shownText('Plus'), findsOneWidget);
      expect(store.bought, isEmpty);
    },
  );

  testWidgets(
    'a free account whose restore leaves the plan 무료 keeps the page and says there was no purchase to restore',
    (tester) async {
      await pumpScreen(tester);

      await openPlan(tester);
      await tapAndSettle(tester, shownText('Restore purchases'));

      expect(store.restores, 1);
      expect(find.byType(PlusPage), findsOneWidget);
      expect(shownText('No purchases to restore'), findsOneWidget);
      expect(shownText('Purchases restored'), findsNothing);
    },
  );

  /// Opens 설정 again over the one shown.
  Future<void> openAgain(WidgetTester tester) async {
    unawaited(
      Navigator.of(tester.element(find.byType(AccountScreen).last)).push(
        MaterialPageRoute<void>(
          builder: (_) => AccountScreen(
            syncSummary: const Text('sync summary'),
            syncRow: const SettingsRow(title: 'sync row'),
            studyRows: (_) => const [],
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
      await openPlan(tester);
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(plans.syncs, 3);
      await back(tester);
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
      await openPlan(tester);
      await tapAndSettle(tester, shownText('Manage subscription'));
      expect(opened, hasLength(1));

      hangs.complete();
      await tester.pumpAndSettle();
      expect(plans.calls.last, 'read');
    },
  );

  testWidgets('opening 설정 again reads the plan again', (tester) async {
    await pumpScreen(tester);
    expect(shownText('Free'), findsOneWidget);
    expect(plans.reads, hasLength(1));

    plans.standing = _plus;
    await openAgain(tester);

    expect(plans.reads, hasLength(3), reason: 'on each side of a sync');
    expect(shownText('Plus'), findsOneWidget);
    expect(lock(), findsNothing);
  });

  testWidgets(
    'a purchase that ends after the page was left is said where the user is, and a cancelled one says nothing',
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
        await openPlan(tester);
        await tester.tap(shownText('Start Plus'));
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(PlusPage), findsNothing);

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
      await openPlan(tester);
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(plans.syncs, 0, reason: 'nothing was bought');

      store.purchase = const Purchased();
      await tapAndSettle(tester, shownText('Start Plus'));
      // The second read is the page's own, as it opened.
      expect(plans.calls, ['read', 'read', 'sync', 'read']);

      await tester.pump(const Duration(seconds: 5));
      await openPlan(tester);
      await tapAndSettle(tester, shownText('Restore purchases'));
      expect(plans.calls, [
        'read',
        'read',
        'sync',
        'read',
        'read',
        'sync',
        'read',
      ]);
    },
  );

  testWidgets(
    'a purchase the server does not show yet says it may take a moment, and the plan stays as it was',
    (tester) async {
      await pumpScreen(tester);

      await openPlan(tester);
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
      await openPlan(tester, row: '내 플랜');
      expect(shownText('사진 1장을 다 썼어요'), findsOneWidget);

      await pumpScreen(tester, standing: used(1), locale: const Locale('ko'));
      await openPlan(tester, row: '내 플랜');
      expect(shownText('사진 1/1장 사용'), findsOneWidget, reason: 'control');
    },
  );

  testWidgets(
    'the page says what 플러스 gives and offers a month and a year, the month chosen; choosing the year changes the renewal line and buys it, in Korean',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));
      store.onBought = () => plans.standing = _plus;
      await openPlan(tester, row: '내 플랜');

      for (final line in [
        '사진 월 100장',
        'AI 연결',
        '₩7,900',
        '₩49,000',
        '한 달 약 ₩4,080',
      ]) {
        expect(shownText(line), findsOneWidget, reason: line);
      }
      const monthly = '매달 자동 갱신, 언제든 해지';
      const yearly = '해마다 자동 갱신, 언제든 해지';
      expect(shownText(monthly), findsOneWidget);
      expect(shownText(yearly), findsNothing);
      SemanticsData said(String label) =>
          tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();
      const year = '연간, 연 ₩49,000, 한 달 약 ₩4,080';
      expect(
        said('월간, 월 ₩7,900').flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      expect(said(year).flagsCollection.isChecked, CheckedState.isFalse);

      await tapAndSettle(tester, shownText('연간'));
      expect(shownText(yearly), findsOneWidget);
      expect(shownText(monthly), findsNothing);
      expect(said(year).flagsCollection.isChecked, CheckedState.isTrue);

      await tapAndSettle(tester, shownText('플러스 시작하기'));
      expect(store.bought.single.period, PlusPeriod.year);
      expect(find.byType(PlusPage), findsNothing);
      expect(shownText('플러스를 시작했어요'), findsOneWidget);
    },
  );

  testWidgets(
    'the photos of 플러스 are not named until the server says how many, and are asked for again while the page is open',
    (tester) async {
      await pumpScreen(tester);
      plans.plusLimit = null;
      await openPlan(tester);
      expect(shownText('More photos'), findsOneWidget);
      final height = tester.getTopLeft(shownText('Monthly'));

      plans.plusLimit = 120;
      await tester.pump(plusPhotosAgainAfter);
      await tester.pumpAndSettle();
      expect(shownText('120 photos a month'), findsOneWidget);
      expect(shownText('More photos'), findsNothing);
      expect(tester.getTopLeft(shownText('Monthly')), height);
    },
  );

  testWidgets(
    'who bought 플러스 opens the page from the plan row and sees the plan, its next payment and the photos, with nothing to buy, in Korean',
    (tester) async {
      final held = PlanStanding(
        plan: Plan.plus,
        source: PlanSource.store,
        renewsOn: DateTime(2027, 12, 28),
        photosUsed: 23,
        photoLimit: 100,
      );
      await pumpScreen(
        tester,
        standing: held,
        locale: const Locale('ko'),
        arrange: () => store.period = PlusPeriod.year,
      );
      await openPlan(tester, row: '내 플랜');
      await tapAndSettle(tester, shownText('플러스 연간'));
      for (final line in ['플러스 연간', '2027년 12월 28일', '23/100장 사용']) {
        expect(shownText(line), findsOneWidget, reason: line);
      }
      expect(shownText('플러스 시작하기'), findsNothing);
      expect(shownText('월간'), findsNothing);
      await tapAndSettle(tester, shownText('구독 관리').last);
      expect(opened.single, store.management);

      await pumpScreen(
        tester,
        standing: _plusEnding,
        locale: const Locale('ko'),
      );
      await openPlan(tester, row: '내 플랜');
      await tapAndSettle(tester, shownText('플러스'));
      expect(shownText('이용 기간'), findsOneWidget);
      expect(shownText('2026년 12월 10일까지'), findsOneWidget);
      expect(shownText('다음 결제일'), findsNothing);
      expect(shownText('플러스'), findsOneWidget, reason: 'no period known');
    },
  );

  testWidgets(
    '플러스 that comes while the page is open turns it to the plan held',
    (tester) async {
      await pumpScreen(tester);
      await openPlan(tester);
      expect(shownText('Start Plus'), findsOneWidget);

      plans.standing = _plus;
      await ProviderScope.containerOf(tester.element(find.byType(PlusPage)))
          .read(planProvider.notifier)
          .refresh();
      await tester.pumpAndSettle();
      expect(find.byType(PlusPage), findsOneWidget);
      expect(shownText('Start Plus'), findsNothing);
      expect(shownText('Next payment'), findsOneWidget);
    },
  );

  /// Opens [PlusPage] by itself, as a photo past the limit does.
  Future<void> openPlus(WidgetTester tester) async {
    unawaited(showPlusPage(tester.element(find.byType(AccountScreen))));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'the Plus page reads the plan as it opens, so a photo used since the last read is counted',
    (tester) async {
      await pumpScreen(tester);
      plans.standing = const PlanStanding(
        plan: Plan.free,
        source: PlanSource.none,
        photosUsed: 5,
        photoLimit: 5,
      );

      await openPlus(tester);

      expect(shownText('5/5 photos used'), findsOneWidget);
    },
  );

  testWidgets(
    'the Plus page keeps the plan shown where the read as it opens fails',
    (tester) async {
      for (final (standing, shown) in [
        (_free, '2/5 photos used'),
        (_plus, 'Next payment'),
      ]) {
        await pumpScreen(tester, standing: standing);
        plans.standing = null;

        await openPlus(tester);

        // A store plan is read on each side of a sync.
        expect(plans.reads, hasLength(standing.canBuy ? 2 : 3));
        expect(shownText(shown), findsOneWidget);
        expect(
          shownText('Start Plus'),
          standing.canBuy ? findsOneWidget : findsNothing,
        );
      }
    },
  );

  testWidgets('the links open the terms, how they refund and the policy', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openPlan(tester);
    for (final link in ['Terms of Service', 'Refunds', 'Privacy Policy']) {
      await tapAndSettle(tester, shownText(link).last);
    }
    expect(opened.map((uri) => '$uri'), [
      'https://knowno.app/terms',
      'https://knowno.app/terms#refund',
      'https://knowno.app/privacy',
    ]);
  });

  testWidgets(
    'when a payment is refunded in full is said on Android, and not on an iPhone, where Apple decides it',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));
      await openPlan(tester, row: '내 플랜');
      expect(shownText('매달 자동 갱신, 언제든 해지'), findsOneWidget);
      expect(
        shownText('7일 안에 사진으로 카드를 만들지 않았으면 전액 환불'),
        defaultTargetPlatform == TargetPlatform.android
            ? findsOneWidget
            : findsNothing,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'on a small phone and at a large text size every part of the page can be reached',
    (tester) async {
      await pumpScreen(tester, locale: const Locale('ko'));
      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpAndSettle();
      await tester.ensureVisible(shownText('내 플랜'));
      await openPlan(tester, row: '내 플랜');
      final button = tester.getRect(shownText('플러스 시작하기'));
      expect(button.bottom, lessThan(640), reason: 'in sight with no scroll');

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(shownText('플러스 시작하기'), 100);
      await tester.pumpAndSettle();
      await tapAndSettle(tester, shownText('플러스 시작하기'));
      expect(store.bought, hasLength(1));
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

    await openPlan(tester);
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
      await openPlan(tester, row: '내 플랜');
      await tapAndSettle(tester, shownText('플러스 시작하기'));

      expect(
        shownText(
          '이 스토어 계정에 이미 구독이 있어요. 구매 복원을 누르면 이 계정으로 옮겨지고, 쓰던 계정에서는 꺼져요.',
        ),
        findsOneWidget,
      );
      await tapAndSettle(tester, shownText('구매 복원'));
      expect(find.byType(PlusPage), findsNothing);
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
    'cancelling keeps the page and says nothing; a payment on hold and a failure say so and keep the page and its button',
    (tester) async {
      await pumpScreen(tester);
      await openPlan(tester);

      store.purchase = const PurchaseCancelled();
      await tapAndSettle(tester, shownText('Start Plus'));
      expect(find.byType(PlusPage), findsOneWidget);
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
      expect(
        plans.reads,
        hasLength(2),
        reason: 'nothing bought, nothing read again',
      );
      expect(store.bought, hasLength(3));
    },
  );

  testWidgets(
    'with no store key a free account keeps its plan and photos used on 내 플랜, and is shown no offer and no AI 연결',
    (tester) async {
      await pumpScreen(tester, sells: false);

      expect(shownText('AI connection'), findsNothing);
      expect(lock(), findsNothing);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(AccountScreen, skipOffstage: false)),
        ).read(purchaseOfferProvider),
        isNull,
      );
      await openPlan(tester);
      expect(find.byType(PlusPage), findsNothing);
      expect(shownText('2/5'), findsOneWidget);
    },
  );

  testWidgets('with no store key a paid plan\'s screen is unchanged', (
    tester,
  ) async {
    await pumpScreen(tester, standing: _plus, sells: false);

    await openPlan(tester);
    expect(shownText('Manage subscription'), findsOneWidget);
    expect(shownText('Restore purchases'), findsOneWidget);
    await back(tester);
    await openAi(tester);
    expect(shownText('Claude'), findsOneWidget);
  });

  testWidgets('with no store key a plan held without buying keeps AI 연결', (
    tester,
  ) async {
    for (final standing in [_admin, _unlimited]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpScreen(tester, standing: standing, sells: false);

      expect(lock(), findsNothing, reason: '$standing');
      await openAi(tester);
      expect(shownText('Claude'), findsOneWidget, reason: '$standing');
    }
  });

  testWidgets(
    'a store with no package to sell says it cannot be bought now, and trying again asks it once more',
    (tester) async {
      await pumpScreen(tester);
      final sold = store.packages;
      store.packages = const [];

      await openPlan(tester);
      const unread = "You can't buy right now.\nPlease try again in a moment.";
      expect(shownText(unread), findsOneWidget);
      expect(
        tester.getRect(shownText('Try again')).top,
        greaterThan(tester.getRect(shownText(unread)).bottom + 100),
        reason: 'where the button that buys stands',
      );
      expect(shownText('Start Plus'), findsNothing);
      expect(shownText('Restore purchases'), findsOneWidget);

      store.packages = sold;
      await tapAndSettle(tester, shownText('Try again'));
      expect(store.offers, 2);
      expect(shownText('Start Plus'), findsOneWidget);
    },
  );

  testWidgets(
    'while the prices are read their room is kept, with the links and nothing to buy',
    (tester) async {
      await pumpScreen(tester);
      final offering = store.offering = Completer<void>();
      await tester.tap(shownText('My plan'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final turning = find.byType(CircularProgressIndicator);
      final room = tester.getRect(
        find.ancestor(of: turning, matching: find.byType(Center)).first,
      );
      expect(shownText('Start Plus'), findsNothing);
      expect(shownText('Try again'), findsNothing);
      expect(shownText('Restore purchases'), findsOneWidget);

      offering.complete();
      await tester.pumpAndSettle();
      expect(turning, findsNothing);
      Rect box(String period) => tester.getRect(
        find
            .ancestor(of: shownText(period), matching: find.byType(InkWell))
            .first,
      );
      expect(box('Monthly').expandToInclude(box('Yearly')), room);
    },
  );

  testWidgets(
    'while the payment is under way the button turns at its size and is read so, and the periods and the restore are faint and cannot be pressed',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester);
      final paying = store.paying = Completer<void>();
      store.purchase = const PurchaseCancelled();
      await openPlan(tester);
      Finder faint(String text) => find.ancestor(
        of: shownText(text),
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity < 1,
        ),
      );
      final button = find.byWidgetPredicate(
        (widget) =>
            widget is AppButton &&
            widget.variant == AppButtonVariant.plainPrimary,
      );
      final size = tester.getSize(button);
      expect(faint('Monthly'), findsNothing);

      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getSize(button), size);
      expect(shownText('Start Plus'), findsNothing);
      expect(
        tester.getSemantics(button),
        isSemantics(label: 'Paying', isLiveRegion: true, isEnabled: false),
      );
      for (final period in ['Monthly', 'Yearly']) {
        expect(faint(period), findsOneWidget, reason: period);
      }
      await tester.tap(shownText('Yearly'), warnIfMissed: false);
      await tester.tap(shownText('Restore purchases'), warnIfMissed: false);
      expect(store.restores, 0);

      paying.complete();
      await tester.pumpAndSettle();
      expect(faint('Monthly'), findsNothing);
      await tapAndSettle(tester, button);
      expect(
        [for (final package in store.bought) package.period],
        [PlusPeriod.month, PlusPeriod.month],
        reason: 'the year pressed meanwhile was not chosen',
      );
      semantics.dispose();
    },
  );

  for (final (name, standing) in [
    ('an admin', _admin),
    ('a 무제한 holder', _unlimited),
  ]) {
    testWidgets(
      '$name is never offered a purchase and never locked, and the page cannot be opened',
      (tester) async {
        await pumpScreen(tester, standing: standing);

        expect(lock(), findsNothing);
        await openPlan(tester);
        expect(find.byType(PlusPage), findsNothing);
        expect(shownText('Manage subscription'), findsNothing);
        expect(shownText('Restore purchases'), findsNothing);
        await back(tester);
        await openAi(tester);
        expect(shownText('Claude'), findsOneWidget);
        await tapAndSettle(tester, shownText('Claude'));
        expect(find.byType(PlusPage), findsNothing);
        expect(
          ProviderScope.containerOf(
            tester.element(find.byType(AccountScreen, skipOffstage: false)),
          ).read(purchaseOfferProvider),
          isNull,
        );
      },
    );
  }

  testWidgets(
    'on the free plan AI 연결 is a locked row, and choosing an AI says it takes Plus and opens the Plus page when asked',
    (tester) async {
      await pumpScreen(tester);

      expect(lock(), findsOneWidget);
      await openAi(tester);
      for (final name in ['Claude', 'ChatGPT']) {
        await tapAndSettle(tester, shownText(name));
        expect(shownText('Available with Plus'), findsOneWidget, reason: name);
        await tapAndSettle(tester, shownText('Close'));
        expect(shownText('Available with Plus'), findsNothing, reason: name);
      }
      expect(find.byType(PlusPage), findsNothing);
      await tapAndSettle(tester, shownText('Claude'));
      await tapAndSettle(tester, shownText('See Plus'));
      expect(find.byType(PlusPage), findsOneWidget);
    },
  );

  testWidgets(
    'with no store key a lapsed account with a connection keeps AI 연결, sees it and is offered nothing',
    (tester) async {
      await pumpScreen(
        tester,
        sells: false,
        arrange: () => ai.connections = [connection('c1', 'Claude')],
      );

      await openAi(tester);
      expect(shownText('Claude'), findsOneWidget);
      expect(shownText('Disconnect'), findsOneWidget);
      expect(shownTextContaining('Try saying this'), findsNothing);
      await tapAndSettle(tester, shownText('ChatGPT'));
      expect(shownText('Available with Plus'), findsOneWidget);
      expect(shownText('See Plus'), findsNothing);
    },
  );

  testWidgets(
    'a plan the server cannot answer offers nothing and locks nothing, and retrying reads it',
    (tester) async {
      await pumpScreen(tester, standing: null);

      expect(shownText('Could not load'), findsOneWidget);
      expect(lock(), findsNothing);

      plans.standing = _free;
      await openPlan(tester);
      expect(shownText('Free'), findsOneWidget);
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
      'in the $mode theme the plan card, the locked AI 연결 and the Plus page meet the tap target and contrast guidelines',
      (tester) async {
        await pumpScreen(tester, themeMode: mode);
        Future<void> meetsGuidelines() async {
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);
        }

        await meetsGuidelines();
        await openPlan(tester);
        await meetsGuidelines();
      },
    );

    testWidgets(
      'in the $mode theme a paid plan card meets the tap target and contrast guidelines',
      (tester) async {
        await pumpScreen(tester, standing: _plus, themeMode: mode);
        await openPlan(tester);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expectScreenTextReadable(tester);
      },
    );
  }

  testWidgets(
    'the address a refund is asked at stays on one line, on a narrow screen and at a large text size',
    (tester) async {
      // The test font's glyphs are all as wide as they are tall. Last in this
      // file, since a font stays loaded.
      await tester.runAsync(loadAppFonts);
      const address = 'sauce@garam.sh로';
      const help =
          '해지는 구독 관리에서 해요. 기간이 남아도 환불받을 수 있어요.\n환불은 $address 주문 번호를 보내 주세요. 기준은 환불 안내에 있어요.';
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpScreen(
        tester,
        standing: _plus,
        locale: const Locale('ko'),
        arrange: () => store.soldBy = PlusStore.googlePlay,
      );
      await openPlan(tester, row: '내 플랜');
      for (final width in [320.0, 360.0, 390.0]) {
        for (final scale in [1.0, 1.4, 2.0]) {
          tester.view.physicalSize = Size(width, 6000);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpAndSettle();
          final (ends, text) = lineEnds(tester, help);
          final word = address.split('').join('\u2060');
          final start = text.indexOf(word);
          expect(start, isNonNegative);
          expect(
            ends.where((end) => end > start && end < start + word.length),
            isEmpty,
            reason: '$width at $scale',
          );
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
