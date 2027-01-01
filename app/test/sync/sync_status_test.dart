import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/settings_list.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/design/theme_choice.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';

import '../contrast.dart';
import '../account/fake_account_service.dart';
import 'device.dart';
import 'fake_sync_server.dart';
import '../word_breaks.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

void main() {
  late Scheduler scheduler;
  setUpAll(() async => scheduler = await Scheduler.load());

  /// The account screen, signed in, over a sync controller that runs only
  /// when the test asks it to. A deck named [deckName] waits to be pushed.
  Future<(SyncController, FakeSyncServer)> pumpScreen(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
    String? deckName,
  }) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final storage = (await tester.runAsync(
      () => SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: themeStorageKeys,
        ),
      ),
    ))!;
    final server = FakeSyncServer(_ada);
    final device = Device('device', server, scheduler);
    if (deckName != null) {
      await tester.runAsync(() => device.deck.createDeck(deckName));
    }
    final account = FakeAccountService(
      const SignedIn(userId: _ada, email: 'ada@example.com'),
    );
    final controller = SyncController(
      account: account,
      synchronizer: device.synchronizer,
      store: device.store,
      media: device.media,
      edits: const Stream.empty(),
      firstRetry: const Duration(hours: 1),
    );
    addTearDown(() async {
      controller.dispose();
      await tester.runAsync(device.close);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountServiceProvider.overrideWithValue(account),
          appVersionProvider.overrideWithValue('1.0.0'),
          accountDataProvider.overrideWithValue(controller),
          syncControllerProvider.overrideWithValue(controller),
          themeStorageProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: themeMode,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AccountScreen(
            syncSummary: const SyncStatusView(),
            syncRow: const SyncStatusRow(),
            studyRows: (_) => const [],
          ),
        ),
      ),
    );
    return (controller, server);
  }

  Future<void> runSync(WidgetTester tester, SyncController controller) async {
    await tester.runAsync(controller.sync);
    await tester.pump();
  }

  /// Opens 계정, which holds the row on sync and its retry.
  Future<void> openAccount(WidgetTester tester) async {
    await tester.tap(shownText('ada@example.com'));
    await tester.pumpAndSettle();
  }

  testWidgets('a run under way shows syncing', (tester) async {
    final (controller, server) = await pumpScreen(tester);
    server.stall = true;

    unawaited(controller.sync());
    await tester.pump();

    expect(shownText('Syncing'), findsOneWidget);
  });

  testWidgets('a finished run shows synced, in Korean', (tester) async {
    final (controller, _) = await pumpScreen(
      tester,
      locale: const Locale('ko'),
    );
    expect(shownText('동기화됨'), findsNothing);

    await runSync(tester, controller);

    expect(shownText('동기화됨'), findsOneWidget);
    // The word says the state; no mark beside it.
    expect(
      find.descendant(
        of: find.byType(SyncStatusView),
        matching: find.byType(AppIcon),
      ),
      findsNothing,
    );
  });

  testWidgets('계정 has a row on sync, with where it stands, in Korean', (
    tester,
  ) async {
    final (controller, _) = await pumpScreen(
      tester,
      locale: const Locale('ko'),
    );
    await runSync(tester, controller);
    await openAccount(tester);

    final row = find.byType(SyncStatusRow);
    expect(
      find.descendant(of: row, matching: shownText('동기화')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: shownText('동기화됨')),
      findsOneWidget,
    );
    expect(shownText('다시 시도'), findsNothing);
  });

  testWidgets('an offline run shows offline, with no retry button', (
    tester,
  ) async {
    final (controller, server) = await pumpScreen(tester);
    server.failure = const SyncOffline('no route to host');

    await runSync(tester, controller);

    expect(shownText('Offline · syncs when connected'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SyncStatusView),
        matching: find.byType(AppIcon),
      ),
      findsNothing,
    );
    await openAccount(tester);
    expect(shownText('Offline · syncs when connected'), findsOneWidget);
    expect(shownText('Try again'), findsNothing);
  });

  testWidgets(
    'a run the server refused a change of says so, with a retry that sends it, in Korean',
    (tester) async {
      final (controller, server) = await pumpScreen(
        tester,
        locale: const Locale('ko'),
        deckName: 'French',
      );
      server.refuses = (row) => '23514';
      await runSync(tester, controller);
      expect(shownText('일부 변경을 동기화하지 못했어요'), findsOneWidget);
      expect(shownText('동기화됨'), findsNothing);
      await openAccount(tester);

      server.refuses = null;
      await tester.tap(shownText('다시 시도'));
      await tester.runAsync(controller.sync);
      await tester.pump();

      expect(shownText('동기화됨'), findsOneWidget);
    },
  );

  for (final failure in [
    const SyncRejected(FormatException('expired')),
    const SyncFailed(FormatException('bad row')),
  ]) {
    testWidgets('${failure.runtimeType} shows a failure whose retry syncs', (
      tester,
    ) async {
      final (controller, server) = await pumpScreen(tester);
      server.failure = failure;
      await runSync(tester, controller);
      expect(shownText("Couldn't sync"), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SyncStatusView),
          matching: find.byType(AppIcon),
        ),
        findsNothing,
      );
      await openAccount(tester);

      server.failure = null;
      await tester.tap(shownText('Try again'));
      await tester.runAsync(controller.sync);
      await tester.pump();

      expect(shownText('Synced'), findsOneWidget);
      expect(shownText("Couldn't sync"), findsNothing);
    });
  }

  for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('the failure line meets the tap target and contrast guidelines '
        'in the ${themeMode.name} theme', (tester) async {
      final (controller, server) = await pumpScreen(
        tester,
        themeMode: themeMode,
      );
      server.failure = const SyncFailed(FormatException('bad row'));
      await runSync(tester, controller);
      await openAccount(tester);
      expect(shownText('Try again'), findsOneWidget);
      expect(find.byType(SettingsPage), findsOneWidget);

      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expectScreenTextReadable(tester);
    });
  }
}
