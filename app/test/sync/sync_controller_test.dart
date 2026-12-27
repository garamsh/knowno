import 'dart:async';
import 'dart:math';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../account/fake_account_service.dart';
import '../media/fakes.dart';
import 'device.dart';
import 'fake_sync_server.dart';

const _ada = UserId('00000000-0000-4000-8000-00000000000a');

/// Completes once [status] holds a value [matches] accepts.
Future<void> until(
  ValueListenable<SyncStatus> status,
  bool Function(SyncStatus) matches,
) {
  final reached = Completer<void>();
  void check() {
    if (matches(status.value) && !reached.isCompleted) reached.complete();
  }

  status.addListener(check);
  check();
  return reached.future.whenComplete(() => status.removeListener(check));
}

/// Draws [value] every time.
class _Drawn implements Random {
  const _Drawn(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  Never nextInt(int max) => throw UnimplementedError();

  @override
  Never nextBool() => throw UnimplementedError();
}

void main() {
  // The controller follows the app's lifecycle through the binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  late Scheduler scheduler;
  late FakeSyncServer server;
  late FakeAccountService account;
  late FakeMediaServer media;
  late Device device;
  late SyncController controller;

  setUpAll(() async => scheduler = await Scheduler.load());

  setUp(() {
    server = FakeSyncServer(_ada);
    account = FakeAccountService()..userId = _ada;
    media = FakeMediaServer();
    device = Device('device', server, scheduler, mediaServer: media);
    controller = SyncController(
      account: account,
      synchronizer: device.synchronizer,
      store: device.store,
      media: device.media,
      edits: device.db.tableUpdates(
        TableUpdateQuery.onAllTables([device.db.decks, device.db.cards]),
      ),
      editDelay: const Duration(milliseconds: 20),
      firstRetry: const Duration(milliseconds: 20),
    )..start();
  });

  tearDown(() async {
    controller.dispose();
    await device.close();
  });

  test('signing in syncs, and signing out stops', () async {
    await device.deck.createDeck('French');
    expect(controller.status.value, isA<SyncIdle>());

    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);

    expect(server.decks, hasLength(1));
    await account.signOut();
    expect(controller.status.value, isA<SyncIdle>());
  });

  test('an edit while signed in syncs after a pause', () async {
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    server.requests.clear();

    await device.deck.createDeck('French');
    await until(controller.status, (status) => status is Syncing);
    await until(controller.status, (status) => status is Synced);

    expect(server.decks, hasLength(1));
  });

  test('an edit while signed out sends nothing', () async {
    await device.deck.createDeck('French');
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(server.requests, isEmpty);
    // Control: the same edit, once signed in, is sent.
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    expect(server.decks, hasLength(1));
  });

  test('a failed run is shown and retried until it succeeds', () async {
    server.failure = const SyncOffline('no route to host');
    await account.signInWithGoogle();
    await until(
      controller.status,
      (status) => status is SyncInterrupted && status.failure is SyncOffline,
    );

    server.failure = null;
    await until(controller.status, (status) => status is Synced);
  });

  test('push reports whether every change reached the server', () async {
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    await device.deck.createDeck('French');
    server.failure = const SyncOffline('no route to host');

    expect(await controller.push(), isFalse);

    server.failure = null;
    expect(await controller.push(), isTrue);
    expect(server.decks, hasLength(1));
  });

  test("a deck's image is uploaded once its deck is pushed, and goes from the server with its deck", () async {
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    final deck = await device.deck.createDeck('French');
    final image = await device.media.addImage(preparedImage(1));

    await device.deck.setImage(deck.id, image);
    await until(controller.status, (status) => status is Syncing);
    await until(controller.status, (status) => status is Synced);
    expect(server.decks.values.single.row.imageMediaId, image.value);
    expect(media.files.keys, [image]);

    await device.deck.deleteDeck(deck.id);
    await until(controller.status, (status) => status is Syncing);
    await until(controller.status, (status) => status is Synced);
    expect(media.files, isEmpty);
    expect(media.rows, isEmpty);
  });

  test('an image the media server does not take keeps push false, and is retried until it lands', () async {
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    final deck = await device.deck.createDeck('French');
    media.offline = true;
    final image = await device.media.addImage(preparedImage(1));
    await device.deck.setImage(deck.id, image);

    expect(await controller.push(), isFalse);
    expect(
      controller.status.value,
      isA<SyncInterrupted>().having(
        (status) => status.failure,
        'failure',
        isA<SyncOffline>(),
      ),
    );
    expect(
      server.decks.values.single.row.imageMediaId,
      image.value,
      reason: 'the rows still sync',
    );

    media.offline = false;
    while (media.files.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(await controller.push(), isTrue);
  });

  test('clear removes every row and the owner', () async {
    await device.deck.createDeck('French');
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    expect(await device.store.owner(), _ada);

    await account.signOut();
    await controller.clear();

    expect(await device.deckNames(), isEmpty);
    expect(await device.db.select(device.db.decks).get(), isEmpty);
    expect(await device.store.owner(), isNull);
  });

  group('while the server asks to be left alone', () {
    late Duration wait;

    setUp(() async {
      controller.dispose();
      wait = Duration.zero;
      controller = SyncController(
        account: account,
        synchronizer: device.synchronizer,
        store: device.store,
        media: device.media,
        edits: device.db.tableUpdates(
          TableUpdateQuery.onAllTables([device.db.decks]),
        ),
        serverWait: () => wait,
        editDelay: const Duration(milliseconds: 20),
        firstRetry: const Duration(milliseconds: 20),
      )..start();
      await account.signInWithGoogle();
      await until(controller.status, (status) => status is Synced);
      server.requests.clear();
      wait = const Duration(milliseconds: 300);
    });

    /// Whether the server gets no request for [time].
    Future<void> expectQuiet(Duration time) async {
      await Future<void>.delayed(time);
      expect(server.requests, isEmpty);
    }

    test('an edit and a resume send nothing until that time has passed, and '
        'then the edit goes', () async {
      final sinceAsked = Stopwatch()..start();
      await device.deck.createDeck('French');
      final binding = TestWidgetsFlutterBinding.instance;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      await expectQuiet(const Duration(milliseconds: 150));

      wait = Duration.zero;
      while (server.decks.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(sinceAsked.elapsedMilliseconds, greaterThanOrEqualTo(300));
    });

    test(
      'a retry that comes due waits again when the server asks for longer',
      () async {
        wait = const Duration(milliseconds: 50);
        await device.deck.createDeck('French');
        await expectQuiet(const Duration(milliseconds: 250));
        wait = Duration.zero;
        await until(controller.status, (status) => status is Syncing);
      },
    );

    test(
      'a trigger during the run the server stopped starts no other',
      () async {
        wait = Duration.zero;
        final entered = Completer<void>();
        final gate = Completer<void>();
        server.beforePush = (_) async {
          if (!entered.isCompleted) entered.complete();
          await gate.future;
        };
        await device.deck.createDeck('French');
        await entered.future;
        final ended = controller.sync();
        var asked = 0;
        server.onRequest = (_, {required done}) {
          asked++;
          wait = const Duration(seconds: 5);
          throw const SyncFailed(FormatException('429'));
        };
        gate.complete();
        await ended;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(asked, 1, reason: 'the push the server refused');
      },
    );

    test('the retry button and sign-out still send', () async {
      await device.deck.createDeck('French');
      await controller.retry();
      expect(server.decks, hasLength(1));

      await device.deck.createDeck('German');
      expect(await controller.push(), isTrue);
      expect(server.decks, hasLength(2));
    });

    test('no file is sent, and the run is not shown as synced', () async {
      final deck = await device.deck.createDeck('French');
      final image = await device.media.addImage(preparedImage(1));
      await device.deck.setImage(deck.id, image);

      await controller.sync();

      expect(media.files, isEmpty);
      expect(controller.status.value, isA<SyncInterrupted>());
      wait = Duration.zero;
      await controller.sync();
      expect(media.files.keys, [image]);
    });
  });

  test('a 429 that names a time stops sync until it, through the client the '
      'app sends with', () async {
    var requests = 0;
    var now = DateTime.utc(2026, 12, 27);
    final retryAfter = RetryAfterClient(
      MockClient((request) async {
        requests++;
        return http.Response(
          'rate limited',
          429,
          headers: {'retry-after': '60'},
          request: request,
        );
      }),
      clock: () => now,
    );
    final client = SupabaseClient(
      'https://example.test',
      'anon-key',
      httpClient: retryAfter,
    );
    addTearDown(client.dispose);
    final limited = Device('limited', SupabaseSyncServer(client), scheduler);
    addTearDown(limited.close);
    await account.signInWithGoogle();
    await until(controller.status, (status) => status is Synced);
    controller.dispose();
    controller = SyncController(
      account: account,
      synchronizer: limited.synchronizer,
      store: limited.store,
      media: limited.media,
      edits: limited.db.tableUpdates(
        TableUpdateQuery.onAllTables([limited.db.decks]),
      ),
      serverWait: () => retryAfter.remaining,
      editDelay: const Duration(milliseconds: 10),
      firstRetry: const Duration(milliseconds: 10),
    )..start();
    await until(controller.status, (status) => status is SyncInterrupted);
    expect(requests, 1);

    await limited.deck.createDeck('French');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(requests, 1);
    // Control: the same edit is sent once the time has passed.
    now = now.add(const Duration(seconds: 61));
    await limited.deck.createDeck('German');
    while (requests < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });

  test('devices that fail together retry apart, half to one and a half times '
      'the backoff later', () async {
    controller.dispose();
    server.failure = const SyncOffline('no route to host');
    await account.signInWithGoogle();
    Future<int> retriedAfter(double drawn) async {
      final device = Device('$drawn', server, scheduler);
      addTearDown(device.close);
      final apart = SyncController(
        account: account,
        synchronizer: device.synchronizer,
        store: device.store,
        media: device.media,
        edits: const Stream.empty(),
        random: _Drawn(drawn),
        firstRetry: const Duration(milliseconds: 400),
      )..start();
      addTearDown(apart.dispose);
      await until(apart.status, (status) => status is SyncInterrupted);
      final waited = Stopwatch()..start();
      await until(apart.status, (status) => status is Syncing);
      return waited.elapsedMilliseconds;
    }

    final [early, late] = await Future.wait([
      retriedAfter(0),
      retriedAfter(0.99),
    ]);
    // A timer never fires early, but reads up to a millisecond short.
    expect(early, greaterThanOrEqualTo(199));
    expect(late, greaterThanOrEqualTo(595));
    expect(early, lessThan(late));
  });

  group('a run under way as the controller is disposed', () {
    /// Starts a run, holds it at its first push, and returns once the
    /// controller has ended it with a failure: [disposed] says whether the
    /// controller was disposed while the run was held.
    Future<void> failRun({required bool disposed}) async {
      await account.signInWithGoogle();
      await until(controller.status, (status) => status is Synced);
      final entered = Completer<void>();
      final gate = Completer<void>();
      server.beforePush = (_) async {
        if (!entered.isCompleted) entered.complete();
        await gate.future;
      };
      await device.deck.createDeck('French');
      await entered.future;
      expect(controller.status.value, isA<Syncing>());

      final ended = controller.sync();
      if (disposed) controller.dispose();
      server.failure = const SyncOffline('lost');
      gate.complete();
      await ended;
    }

    test('ends without touching its status or scheduling a retry', () async {
      await failRun(disposed: true);

      expect(controller.status.value, isA<Syncing>());
      // The retry the failure would have scheduled must not run.
      server.failure = null;
      server.requests.clear();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(server.requests, isEmpty);
    });

    test(
      'control: a controller not disposed shows the failure and retries',
      () async {
        await failRun(disposed: false);

        expect(controller.status.value, isA<SyncInterrupted>());
        server.failure = null;
        await until(controller.status, (status) => status is Synced);
      },
    );
  });
}
