import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/account/src/legal.dart';
import 'package:knowno/account/src/plan.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_sheet.dart';
import 'package:knowno/design/settings_list.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/theme_choice.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../contrast.dart';
import 'fake_account_data.dart';
import 'fake_account_service.dart';
import 'fake_plan.dart';
import '../word_breaks.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

void main() {
  Future<void> pumpScreen(
    WidgetTester tester,
    AccountService service, {
    Locale locale = const Locale('en'),
    AccountData? data,
    String? themeMode,
    LinkOpener? opener,
    FakePlanServer? plans,
    FakePurchaseStore? store,
  }) async {
    // Tall enough for every group to be built, as the plan and AI 연결 groups
    // push the rows below them out of the default window's reach.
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountServiceProvider.overrideWithValue(service),
          appVersionProvider.overrideWithValue('1.0.0'),
          planServerProvider.overrideWithValue(plans ?? FakePlanServer()),
          purchaseStoreProvider.overrideWithValue(store ?? FakePurchaseStore()),
          accountDataProvider.overrideWithValue(data ?? FakeAccountData()),
          themeStorageProvider.overrideWithValue(storage),
          if (opener != null) linkOpenerProvider.overrideWithValue(opener),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: ref.watch(themeModeProvider),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AccountScreen(
              syncSummary: const Text('sync summary'),
              syncRow: const SettingsRow(title: 'sync row'),
              studyRows: (_) => const [SettingsRow(title: 'study setting')],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps [text] and lets a dialog open over the sign-out progress
  /// indicator, which never settles.
  Future<void> tapAndOpen(WidgetTester tester, String text) async {
    await tester.tap(shownText(text));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tapAndSettle(WidgetTester tester, String text) async {
    await tester.tap(shownText(text));
    await tester.pumpAndSettle();
  }

  /// Opens 계정 from the account's card.
  Future<void> openAccount(WidgetTester tester, String email) =>
      tapAndSettle(tester, email);

  testWidgets('a restored session opens signed in', (tester) async {
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'grace@example.com'),
      ),
    );

    expect(shownText('grace@example.com'), findsOneWidget);
  });

  testWidgets(
    'titled 설정, the first page has the account, then 내 플랜 and AI 연결, then 학습, 화면 and 앱 정보, and nothing else, in Korean',
    (tester) async {
      await pumpScreen(
        tester,
        FakeAccountService(
          const SignedIn(userId: _ada, email: 'grace@example.com'),
        ),
        plans: FakePlanServer(
          const PlanStanding(plan: Plan.pro, source: PlanSource.admin),
        ),
        locale: const Locale('ko'),
      );

      expect(
        tester.getSemantics(shownText('설정')).flagsCollection.isHeader,
        isTrue,
      );
      double top(Finder finder) => tester.getRect(finder).top;
      final order = [
        shownText('설정'),
        shownText('grace@example.com'),
        shownText('sync summary'),
        shownText('내 플랜'),
        shownText('AI 연결'),
        shownText('학습'),
        shownText('화면'),
        shownText('앱 정보'),
      ];
      for (final (index, finder) in order.indexed.skip(1)) {
        expect(finder, findsOneWidget);
        expect(top(order[index - 1]), lessThan(top(finder)));
      }
      expect(shownText('프로'), findsOneWidget);
      expect(shownText('시스템'), findsOneWidget);
      expect(shownText('1.0.0'), findsOneWidget);
      // What the pages hold is not on the first one.
      for (final words in ['로그아웃', '계정 삭제', '테마', 'study setting', '이용약관']) {
        expect(shownText(words), findsNothing, reason: words);
      }
    },
  );

  testWidgets(
    '계정 has the email and the sync row over 로그아웃 and 계정 삭제, which two taps reach, in Korean',
    (tester) async {
      await pumpScreen(
        tester,
        FakeAccountService(
          const SignedIn(userId: _ada, email: 'grace@example.com'),
        ),
        locale: const Locale('ko'),
      );

      await openAccount(tester, 'grace@example.com');

      double top(Finder finder) => tester.getRect(finder).top;
      final order = [
        shownText('계정'),
        shownText('이메일'),
        shownText('sync row'),
        shownText('로그아웃'),
        shownText('계정 삭제'),
      ];
      for (final (index, finder) in order.indexed.skip(1)) {
        expect(finder, findsOneWidget);
        expect(top(order[index - 1]), lessThan(top(finder)));
      }
      expect(shownText('grace@example.com'), findsOneWidget);
      await tapAndSettle(tester, '계정 삭제');
      expect(shownText('계정을 삭제할까요?'), findsOneWidget);
    },
  );

  testWidgets('학습 opens its rows, in Korean', (tester) async {
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'grace@example.com'),
      ),
      locale: const Locale('ko'),
    );

    await tapAndSettle(tester, '학습');

    expect(shownText('study setting'), findsOneWidget);
  });

  testWidgets('signing out returns to the signed-out state', (tester) async {
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      ),
    );
    await openAccount(tester, 'ada@example.com');

    await tapAndSettle(tester, 'Sign out');

    expect(shownText('ada@example.com'), findsNothing);
  });

  testWidgets('signing out pushes, then clears the device\'s data', (
    tester,
  ) async {
    final data = FakeAccountData();
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      ),
      data: data,
    );
    await openAccount(tester, 'ada@example.com');

    await tapAndSettle(tester, 'Sign out');

    expect([data.pushes, data.clears], [1, 1]);
    expect(shownText('Sign out without syncing?'), findsNothing);
    expect(shownText('ada@example.com'), findsNothing);
  });

  testWidgets(
    'unsynced changes warn before signing out, in Korean, and cancelling keeps the account and its data',
    (tester) async {
      final data = FakeAccountData()..pushSucceeds = false;
      final service = FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      );
      await pumpScreen(tester, service, data: data, locale: const Locale('ko'));
      await openAccount(tester, 'ada@example.com');

      await tapAndOpen(tester, '로그아웃');

      expect(shownText('동기화하지 않고 로그아웃할까요?'), findsOneWidget);
      await tapAndSettle(tester, '취소');
      expect(service.state, isA<SignedIn>());
      expect(data.clears, 0);
      expect(shownText('ada@example.com'), findsOneWidget);
    },
  );

  testWidgets('signing out anyway signs out and clears the device\'s data', (
    tester,
  ) async {
    final data = FakeAccountData()..pushSucceeds = false;
    final service = FakeAccountService(
      const SignedIn(userId: _ada, email: 'ada@example.com'),
    );
    await pumpScreen(tester, service, data: data);
    await openAccount(tester, 'ada@example.com');

    await tapAndOpen(tester, 'Sign out');
    await tapAndSettle(tester, 'Sign out anyway');

    expect(service.state, isA<SignedOut>());
    expect(data.clears, 1);
  });

  for (final mode in ['light', 'dark']) {
    testWidgets(
      'in the $mode theme the screen and the unsynced warning meet the tap target and contrast guidelines',
      (tester) async {
        Future<void> meetsGuidelines() async {
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);
        }

        await pumpScreen(
          tester,
          FakeAccountService(
            const SignedIn(userId: _ada, email: 'ada@example.com'),
          ),
          data: FakeAccountData()..pushSucceeds = false,
          themeMode: mode,
        );

        await openAccount(tester, 'ada@example.com');
        expect(
          Theme.of(tester.element(shownText('Sign out'))).brightness.name,
          mode,
        );
        await meetsGuidelines();

        await tapAndOpen(tester, 'Sign out');
        expect(shownText('Sign out without syncing?'), findsOneWidget);
        await meetsGuidelines();
      },
    );
  }

  testWidgets('data that cannot be cleared is reported after signing out', (
    tester,
  ) async {
    final data = FakeAccountData()
      ..clearFailure = const AccountDataNotCleared(FormatException('disk'));
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      ),
      data: data,
    );
    await openAccount(tester, 'ada@example.com');

    await tapAndSettle(tester, 'Sign out');

    expect(
      shownText(
        "Couldn't delete this device's data. It's deleted when another account signs in.",
      ),
      findsOneWidget,
    );
    expect(shownText('ada@example.com'), findsNothing);
  });

  group('deleting the account', () {
    FakeAccountService signedIn() => FakeAccountService(
      const SignedIn(userId: _ada, email: 'ada@example.com'),
    );

    testWidgets(
      'is a red row under 로그아웃 with no second line, its consequence said by the confirmation alone, in Korean',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpScreen(tester, signedIn(), locale: const Locale('ko'));
        await openAccount(tester, 'ada@example.com');

        final row = shownText('계정 삭제');
        expect(
          tester.getRect(shownText('로그아웃')).top,
          lessThan(tester.getRect(row).top),
        );
        expect(
          tester.widget<Text>(row).style?.color,
          AppColors.light.dontKnowText,
        );
        expect(
          tester.getSemantics(row),
          isSemantics(label: '계정 삭제', hasTapAction: true),
        );
        // The control: sign-out is drawn in ink, not red.
        expect(
          tester.widget<Text>(shownText('로그아웃')).style?.color,
          isNot(AppColors.light.dontKnowText),
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'asks first, saying what goes and what stays, with cancel above a red delete, in Korean',
      (tester) async {
        await pumpScreen(tester, signedIn(), locale: const Locale('ko'));
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, '계정 삭제');

        expect(shownText('계정을 삭제할까요?'), findsOneWidget);
        expect(
          shownText(
            '서버와 이 기기의 노트, 카드, 학습 기록이 모두 삭제되고, 다른 사람이 가져간 노트는 남아요. 로그인에 쓴 이메일이나 Google·Apple 계정에는 영향이 없어요.',
          ),
          findsOneWidget,
        );
        final cancel = widgetWithShownText(AppButton, '취소');
        final delete = widgetWithShownText(AppButton, '삭제');
        expect(
          tester.getRect(cancel).bottom,
          lessThanOrEqualTo(tester.getRect(delete).top),
        );
        expect(
          tester.widget<AppButton>(delete).variant,
          AppButtonVariant.destructiveFinal,
        );
      },
    );

    group('on a store plan', () {
      const storePlan = PlanStanding(plan: Plan.plus, source: PlanSource.store);
      const adminPlan = PlanStanding(plan: Plan.pro, source: PlanSource.admin);
      const note =
          'Deleting your account does not cancel your store subscription. The store keeps billing you until you cancel it there.';

      testWidgets(
        'says the subscription is not cancelled and offers 구독 관리, which opens the store page; an admin-given plan is the control',
        (tester) async {
          final store = FakePurchaseStore();
          final opened = <Uri>[];
          await pumpScreen(
            tester,
            signedIn(),
            plans: FakePlanServer(storePlan),
            store: store,
            opener: (url) async {
              opened.add(url);
              return true;
            },
          );
          await openAccount(tester, 'ada@example.com');

          await tapAndSettle(tester, 'Delete account');
          expect(shownTextContaining(note), findsOneWidget);
          final manage = find.descendant(
            of: find.byType(AppSheet),
            matching: shownText('Manage subscription'),
          );
          expect(manage, findsOneWidget);
          await tester.tap(manage);
          await tester.pumpAndSettle();
          expect(opened, [store.management]);
          expect(find.byType(AppSheet), findsOneWidget, reason: 'sheet stays');

          // Deletion is not blocked: the sheet's delete still deletes.
          await tapAndSettle(tester, 'Delete');
          expect(find.byType(AppSheet), findsNothing);
        },
      );

      testWidgets('is unchanged on an admin-given plan', (tester) async {
        await pumpScreen(tester, signedIn(), plans: FakePlanServer(adminPlan));
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, 'Delete account');
        expect(shownTextContaining('store subscription'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(AppSheet),
            matching: shownText('Manage subscription'),
          ),
          findsNothing,
        );
      });

      testWidgets('is unchanged while the plan is unknown', (tester) async {
        await pumpScreen(tester, signedIn(), plans: FakePlanServer(null));
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, 'Delete account');
        expect(shownTextContaining('store subscription'), findsNothing);
        expect(shownText('Manage subscription'), findsNothing);
      });

      testWidgets('never blocks deleting', (tester) async {
        final service = signedIn();
        await pumpScreen(tester, service, plans: FakePlanServer(storePlan));
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, 'Delete account');
        await tapAndSettle(tester, 'Delete');

        expect(service.deletions, 1);
        expect(service.state, isA<SignedOut>());
      });
    });

    testWidgets('cancelling keeps the account and its data', (tester) async {
      final service = signedIn();
      final data = FakeAccountData();
      await pumpScreen(tester, service, data: data);
      await openAccount(tester, 'ada@example.com');

      await tapAndSettle(tester, 'Delete account');
      await tapAndSettle(tester, 'Cancel');

      expect(service.deletions, 0);
      expect(service.state, isA<SignedIn>());
      expect([data.pushes, data.clears], [0, 0]);
      expect(shownText('ada@example.com'), findsOneWidget);
    });

    testWidgets(
      'deleting signs out and clears the device\'s data without pushing first',
      (tester) async {
        final service = signedIn();
        final data = FakeAccountData();
        await pumpScreen(tester, service, data: data);
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, 'Delete account');
        await tapAndSettle(tester, 'Delete');

        expect(service.deletions, 1);
        expect(service.state, isA<SignedOut>());
        expect([data.pushes, data.clears], [0, 1]);
        expect(find.byType(SnackBar), findsNothing);
      },
    );

    testWidgets(
      'a cancelled Apple sheet cancels the deletion: nothing is deleted, signed out or cleared, and no message is shown',
      (tester) async {
        final service = signedIn()..cancelDeletion = true;
        final data = FakeAccountData();
        await pumpScreen(tester, service, data: data);
        await openAccount(tester, 'ada@example.com');

        await tapAndSettle(tester, 'Delete account');
        await tapAndSettle(tester, 'Delete');

        expect(service.deletions, 0);
        expect(service.state, isA<SignedIn>());
        expect([data.pushes, data.clears], [0, 0]);
        expect(find.byType(SnackBar), findsNothing);
        expect(shownText('ada@example.com'), findsOneWidget);
        // The row answers a new tap, and a deletion that goes through ends
        // the session (the control).
        service.cancelDeletion = false;
        await tapAndSettle(tester, 'Delete account');
        await tapAndSettle(tester, 'Delete');
        expect(service.deletions, 1);
        expect(service.state, isA<SignedOut>());
      },
    );

    for (final (failure, message) in [
      (
        const AccountOffline(FormatException('offline')),
        "Couldn't reach the server. Check your internet connection.",
      ),
      (
        const AccountRejected(FormatException('401')),
        "Couldn't delete your account. Try again.",
      ),
    ]) {
      testWidgets(
        'a deletion failing as ${failure.runtimeType} says so and keeps the account and its data',
        (tester) async {
          final service = signedIn()..deletionFailure = failure;
          final data = FakeAccountData();
          await pumpScreen(tester, service, data: data);
          await openAccount(tester, 'ada@example.com');

          await tapAndSettle(tester, 'Delete account');
          await tapAndSettle(tester, 'Delete');

          expect(shownText(message), findsOneWidget);
          expect(service.state, isA<SignedIn>());
          expect(data.clears, 0);
          expect(shownText('ada@example.com'), findsOneWidget);
        },
      );
    }

    testWidgets('data that cannot be cleared after deleting is reported', (
      tester,
    ) async {
      final service = signedIn();
      final data = FakeAccountData()
        ..clearFailure = const AccountDataNotCleared(FormatException('disk'));
      await pumpScreen(tester, service, data: data);
      await openAccount(tester, 'ada@example.com');

      await tapAndSettle(tester, 'Delete account');
      await tapAndSettle(tester, 'Delete');

      expect(service.deletions, 1);
      expect(
        shownText(
          "Couldn't delete this device's data. It's deleted when another account signs in.",
        ),
        findsOneWidget,
      );
    });

    for (final mode in ['light', 'dark']) {
      testWidgets(
        'in the $mode theme the row and the confirmation meet the tap target and contrast guidelines',
        (tester) async {
          await pumpScreen(tester, signedIn(), themeMode: mode);
          await openAccount(tester, 'ada@example.com');
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);

          await tapAndSettle(tester, 'Delete account');
          expect(shownText('Delete your account?'), findsOneWidget);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expectScreenTextReadable(tester);
        },
      );
    }
  });

  testWidgets('the sync summary shows only while signed in', (tester) async {
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      ),
    );
    expect(shownText('sync summary'), findsOneWidget);
    await openAccount(tester, 'ada@example.com');

    await tapAndSettle(tester, 'Sign out');

    expect(shownText('sync summary'), findsNothing);
  });

  testWidgets(
    'an offline sign-out signs out and reports the server out of reach',
    (tester) async {
      await pumpScreen(
        tester,
        FakeAccountService(
          const SignedIn(userId: _ada, email: 'ada@example.com'),
        )..failure = const AccountOffline(FormatException('offline')),
      );
      await openAccount(tester, 'ada@example.com');

      await tapAndSettle(tester, 'Sign out');

      expect(
        shownText("Couldn't reach the server. Check your internet connection."),
        findsOneWidget,
      );
      expect(shownText('ada@example.com'), findsNothing);
    },
  );

  testWidgets('tap targets carry labels', (tester) async {
    await pumpScreen(
      tester,
      FakeAccountService(
        const SignedIn(userId: _ada, email: 'ada@example.com'),
      ),
    );

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets(
    '화면 shows the choice, and its page chooses system, light or dark, applying a choice at once, in Korean',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpScreen(
        tester,
        FakeAccountService(
          const SignedIn(userId: _ada, email: 'ada@example.com'),
        ),
        locale: const Locale('ko'),
      );
      expect(shownText('시스템'), findsOneWidget);

      await tapAndSettle(tester, '화면');
      Brightness brightness() =>
          Theme.of(tester.element(shownText('다크'))).brightness;
      expect(brightness(), Brightness.light);
      expect(shownText('테마'), findsOneWidget);
      expect(
        tester.getSemantics(shownText('시스템')),
        isSemantics(label: '시스템', isSelected: true, hasSelectedState: true),
      );

      await tapAndSettle(tester, '다크');

      expect(brightness(), Brightness.dark);
      expect(
        tester.getSemantics(shownText('다크')),
        isSemantics(label: '다크', isSelected: true, hasSelectedState: true),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // The first page's 화면 row names the choice.
      expect(shownText('다크'), findsOneWidget);
    },
  );

  testWidgets(
    '앱 정보 has the version, and its links open the terms and the privacy policy on the web outside the app',
    (tester) async {
      final opened = <Uri>[];
      await pumpScreen(
        tester,
        FakeAccountService(
          const SignedIn(userId: _ada, email: 'grace@example.com'),
        ),
        opener: (uri) async {
          opened.add(uri);
          return true;
        },
      );

      await tapAndSettle(tester, 'About');
      expect(shownText('Version'), findsOneWidget);
      expect(shownText('1.0.0'), findsOneWidget);
      await tapAndSettle(tester, 'Terms of Service');
      await tapAndSettle(tester, 'Privacy Policy');

      expect(opened, [
        Uri.parse('https://knowno.app/terms'),
        Uri.parse('https://knowno.app/privacy'),
      ]);
      expect(find.byType(SnackBar), findsNothing);
    },
  );
}
