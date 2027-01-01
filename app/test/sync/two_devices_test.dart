// Each request to the stack carries its own bound, the request timeout the
// app treats as offline, so the file sets no bound over a test's sum of them.
@Timeout.none
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/study.dart';
import 'package:knowno/sync/sync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../media/fakes.dart';
import 'bounded_auth.dart';
import 'device.dart';
import '../study/study_storage.dart';

/// The local Supabase stack `scripts/test-sync.ts` starts, named by the
/// environment it runs this file in.
const _urlVariable = 'KNOWNO_SYNC_TEST_URL';
const _keyVariable = 'KNOWNO_SYNC_TEST_KEY';
const _dbVariable = 'KNOWNO_SYNC_TEST_DB_CONTAINER';

List<Content> _text(String text) => [TextContent(text)];

/// Runs [beforePost] ahead of each POST the client sends, with the table or
/// function it names: every row a sync run pushes goes in one.
class _Interleaved extends http.BaseClient {
  final _inner = http.Client();
  Future<void> Function(String table)? beforePost;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method == 'POST') {
      await beforePost?.call(request.url.pathSegments.last);
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

void main() {
  final url = Platform.environment[_urlVariable];
  final key = Platform.environment[_keyVariable];
  final db = Platform.environment[_dbVariable];
  final skip = url == null || key == null || db == null
      ? 'needs the local Supabase stack that scripts/test-sync.ts starts, '
            'which sets $_urlVariable, $_keyVariable and $_dbVariable'
      : null;

  late Scheduler scheduler;
  late UserId account;
  late Device a;
  late Device b;
  late String email;
  final clients = <SupabaseClient>[];

  setUpAll(() async {
    if (skip != null) return;
    scheduler = await Scheduler.load();
  });

  /// Two devices signed in to one new account, each with its own client.
  setUp(() async {
    if (skip != null) return;
    email = 'sync-${DateTime.now().microsecondsSinceEpoch}@example.com';
    const password = 'two-devices-password';
    // Password sign-in needs no PKCE flow, and so no storage for its verifier.
    const options = AuthClientOptions(authFlowType: AuthFlowType.implicit);
    final first = SupabaseClient(url!, key!, authOptions: options);
    final second = SupabaseClient(url, key, authOptions: options);
    clients.addAll([first, second]);
    final firstServer = SupabaseSyncServer(first);
    final secondServer = SupabaseSyncServer(second);
    // Signing in is bounded as each sync request is.
    final bound = firstServer.timeout;
    await signUpWithinBound(first, email, password, bound);
    await withinBound(
      bound,
      (_) => second.auth.signInWithPassword(email: email, password: password),
    );
    expect(first.auth.currentUser?.email, email);
    account = UserId(first.auth.currentUser!.id);
    expect(second.auth.currentUser?.id, account.value);
    a = Device('a', firstServer, scheduler);
    b = Device('b', secondServer, scheduler);
  });

  tearDown(() async {
    if (skip != null) return;
    await a.close();
    await b.close();
    for (final client in clients) {
      await client.dispose();
    }
    clients.clear();
  });

  Future<Deck> shared() async {
    final deck = await a.deck.createDeck('French');
    await a.sync(account);
    await b.sync(account);
    return deck;
  }

  /// Runs [sql] in the stack's database as its owner, and returns its output.
  Future<String> psql(String sql) async {
    final result = await Process.run('docker', [
      'exec',
      db!,
      'psql',
      '-U',
      'postgres',
      '-d',
      'postgres',
      '-v',
      'ON_ERROR_STOP=1',
      '-Atc',
      sql,
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return (result.stdout as String).trim();
  }

  /// A third device on the account, whose requests pass through [requests].
  Future<Device> phoneThrough(_Interleaved requests) async {
    final client = SupabaseClient(
      url!,
      key!,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
      httpClient: requests,
    );
    clients.add(client);
    await client.auth.signInWithPassword(
      email: email,
      password: 'two-devices-password',
    );
    final phone = Device('phone', SupabaseSyncServer(client), scheduler);
    addTearDown(phone.close);
    return phone;
  }

  Future<Card> addCard(Device device, Deck deck, String front) async {
    final saved = await device.deck.addCard(
      deck.id,
      front: _text(front),
      back: _text('$front back'),
      allowDuplicate: true,
    );
    return (saved as CardSaved).card;
  }

  test('a deck and card created on A appear on B', () async {
    final deck = await a.deck.createDeck('French');
    await addCard(a, deck, 'chat');
    expect(await b.deckNames(), isEmpty);

    await a.sync(account);
    await b.sync(account);

    expect(await b.deckNames(), ['French']);
    final cards = await b.deck.listCards(deck.id);
    expect(cards.map((card) => plainText(card.front)), ['chat']);
  }, skip: skip);

  test("a deck's cover chosen on A reaches B, and a deck without one stays without", () async {
    final french = await a.deck.createDeck('French');
    final spanish = await a.deck.createDeck('Spanish');
    await a.deck.setCover(french.id, Cover.fan);

    await a.sync(account);
    await b.sync(account);

    final onB = await b.deck.getDeck(french.id);
    expect(onB.icon, chosenCoverKey(Cover.fan));
    final plain = await b.deck.getDeck(spanish.id);
    expect(plain.icon, isNull);
  }, skip: skip);

  test("a deck's image set on A reaches B as its media id, and so does its removal", () async {
    final deck = await a.deck.createDeck('French');
    final image = await a.media.addImage(preparedImage(1));
    await a.deck.setImage(deck.id, image);

    await a.sync(account);
    await b.sync(account);
    expect((await b.deck.getDeck(deck.id)).image, image);

    // A later edit, so it wins over the row both devices hold.
    a.now = a.now.add(const Duration(minutes: 1));
    await a.deck.setImage(deck.id, null);
    await a.sync(account);
    await b.sync(account);
    expect((await b.deck.getDeck(deck.id)).image, isNull);
  }, skip: skip);

  test("a card's template reaches B, and a newer build's template and blocks come through unchanged", () async {
    final deck = await a.deck.createDeck('French');
    await a.deck.addCard(
      deck.id,
      front: [const ClozeContent('{{c1::Paris}} is in France')],
      back: _text('Paris is in France'),
    );
    // A card as a newer build writes it: a template and block versions
    // this build does not know.
    final front = [
      {
        'type': 'image',
        'v': 3,
        'id': 'img',
        'payload': {'media': 'm1'},
        'boxes': [1, 2],
      },
    ];
    await a.db
        .into(a.db.cards)
        .insert(
          CardsCompanion.insert(
            id: const Uuid().v4(),
            deckId: deck.id.value,
            front: jsonEncode(front),
            back: '[{"type":"text","v":1,"payload":{"text":"cat"}}]',
            cardKey: 'image',
            source: 'manual',
            template: const Value('image_occlusion'),
            templateVersion: const Value(2),
            createdAt: a.now,
            updatedAt: a.now,
          ),
        );

    await a.sync(account);
    await b.sync(account);

    final onB = {
      for (final row in await b.db.select(b.db.cards).get())
        row.template: (row.templateVersion, jsonDecode(row.front)),
    };
    expect(onB['free']?.$1, 2);
    expect(onB['image_occlusion']?.$1, 2);
    expect(onB['image_occlusion']?.$2, front, reason: 'kept as written');
  }, skip: skip);

  test('an edit conflict keeps the later edit on both devices', () async {
    final deck = await shared();
    a.now = a.now.add(const Duration(minutes: 2));
    b.now = b.now.add(const Duration(minutes: 1));
    await a.deck.renameDeck(deck.id, 'Later');
    await b.deck.renameDeck(deck.id, 'Earlier');

    // A pushes first; B's earlier edit then reaches the server and loses.
    await a.sync(account);
    await b.sync(account);
    await a.sync(account);

    expect(await a.deckNames(), ['Later']);
    expect(await b.deckNames(), ['Later']);
  }, skip: skip);

  test('a delete beats a later concurrent edit on both devices', () async {
    final deck = await shared();
    a.now = a.now.add(const Duration(minutes: 1));
    b.now = b.now.add(const Duration(minutes: 2));
    await a.deck.deleteDeck(deck.id);
    await b.deck.renameDeck(deck.id, 'Edited after');

    await b.sync(account);
    await a.sync(account);
    await b.sync(account);

    expect(await a.deckNames(), isEmpty);
    expect(await b.deckNames(), isEmpty);
  }, skip: skip);

  for (final target in ['card', 'deck']) {
    test('a $target deleted on another device between a run\'s pull and its '
        'push stays deleted', () async {
      final deck = await shared();
      final gone = await addCard(a, deck, 'chat');
      await a.sync(account);
      final between = _Interleaved();
      final phone = await phoneThrough(between);
      await phone.sync(account);
      phone.now = phone.now.add(const Duration(minutes: 2));
      await phone.deck.renameDeck(deck.id, 'Edited on the phone');
      await phone.deck.editCard(
        gone,
        front: _text('edited on the phone'),
        back: _text('back'),
        allowDuplicate: true,
      );
      // A card of another note in the same request, which the server takes.
      final other = await phone.deck.createDeck('German');
      await addCard(phone, other, 'Katze');
      await phone.answer(gone.id, 'good');

      var deleted = false;
      between.beforePost = (table) async {
        if (deleted || (table != 'decks' && table != 'cards')) return;
        a.now = a.now.add(const Duration(minutes: 1));
        if (target == 'card') {
          await a.deck.deleteCard(gone.id);
        } else {
          await a.deck.deleteDeck(deck.id);
        }
        await a.sync(account);
        deleted = true;
      };
      expect(await phone.synchronizer.run(account), isTrue);
      expect(deleted, isTrue);
      expect(await phone.store.unsyncedDecks(), isEmpty);
      expect(await phone.store.unsyncedCards(), isEmpty);
      expect(await phone.store.unsyncedReviews(), isEmpty);
      expect(
        await psql(
          'select deleted_at is not null from public.cards '
          "where id = '${gone.id.value}'",
        ),
        't',
      );
      expect(
        await psql(
          'select deleted_at is not null from public.decks '
          "where id = '${deck.id.value}'",
        ),
        target == 'deck' ? 't' : 'f',
      );
      expect(
        await psql(
          'select count(*) from public.reviews '
          "where card_id = '${gone.id.value}'",
        ),
        '1',
      );

      await phone.sync(account);
      await a.sync(account);
      for (final device in [a, phone]) {
        final names = await device.deckNames();
        if (target == 'deck') {
          expect(names, ['German'], reason: device.name);
        } else {
          expect(
            await device.deck.listCards(deck.id),
            isEmpty,
            reason: device.name,
          );
        }
        expect(
          (await device.deck.listCards(other.id))
              .map((c) => plainText(c.front)),
          ['Katze'],
          reason: device.name,
        );
      }
    }, skip: skip);
  }

  test(
    'two devices that edit and answer their own cards and a common one '
    'keep every answer through a run cut before its answers are sent',
    () async {
      final deck = await shared();
      final own = await addCard(a, deck, 'own of a');
      final theirs = await addCard(a, deck, 'own of the phone');
      final common = await addCard(a, deck, 'common');
      await a.sync(account);
      final requests = _Interleaved();
      final phone = await phoneThrough(requests);
      await phone.sync(account);
      Future<void> edit(Device device, Card card, String front) =>
          device.deck.editCard(
            card,
            front: _text(front),
            back: _text('back'),
            allowDuplicate: true,
          );
      a.now = a.now.add(const Duration(minutes: 1));
      phone.now = phone.now.add(const Duration(minutes: 2));
      await edit(a, own, 'edited by a');
      await edit(a, common, 'common by a');
      await edit(phone, theirs, 'edited by the phone');
      await edit(phone, common, 'common by the phone');
      for (final card in [own, common]) {
        await a.answer(card.id, 'good');
      }
      for (final card in [theirs, common]) {
        await phone.answer(card.id, 'again');
      }
      final answered = {
        for (final device in [a, phone])
          for (final review in await device.db.select(device.db.reviews).get())
            review.id,
      };
      expect(answered, hasLength(4));

      await a.sync(account);
      var cut = 0;
      requests.beforePost = (table) async {
        if (table != 'reviews') return;
        cut++;
        throw http.ClientException('cut');
      };
      await expectLater(phone.sync(account), throwsA(isA<SyncFailure>()));
      expect(cut, isPositive);
      expect(await phone.store.unsyncedReviews(), hasLength(2));
      requests.beforePost = null;
      await phone.sync(account);
      await a.sync(account);

      for (final device in [a, phone]) {
        expect(
          {
            for (final review
                in await device.db.select(device.db.reviews).get())
              review.id,
          },
          answered,
          reason: device.name,
        );
        expect(
          {
            for (final card in await device.deck.listCards(deck.id))
              plainText(card.front),
          },
          {'edited by a', 'edited by the phone', 'common by the phone'},
          reason: device.name,
        );
      }
    },
    skip: skip,
  );

  test('reviews made offline on both converge, with each card state the '
      'engine fold of the union', () async {
    final deck = await shared();
    final card = await addCard(a, deck, 'chat');
    await a.sync(account);
    await b.sync(account);
    a.now = a.now.add(const Duration(days: 1));
    b.now = b.now.add(const Duration(days: 2));
    await a.answer(card.id, 'good', fuzz: 0.2);
    await b.answer(card.id, 'again', fuzz: 0.7);
    final before = (await a.stateOf(card.id))!;

    await a.sync(account);
    await b.sync(account);
    await a.sync(account);

    final union = (await a.foldOf(card.id))!;
    expect(before.stability, isNot(union.stability));
    for (final device in [a, b]) {
      final reviews = await device.db.select(device.db.reviews).get();
      expect(
        {for (final review in reviews) review.rating: review.fuzzFactor},
        {'good': 0.2, 'again': 0.7},
        reason: device.name,
      );
      final state = (await device.stateOf(card.id))!;
      expect(
        [state.stability, state.difficulty, state.due.millisecondsSinceEpoch],
        // The server answers with 15 digits of a number.
        [
          closeTo(union.stability, 1e-12),
          closeTo(union.difficulty, 1e-12),
          union.due.millisecondsSinceEpoch,
        ],
        reason: device.name,
      );
    }
  }, skip: skip);

  test('an answer and its toggle written as the web app writes them '
      'converge with a phone\'s offline answer on both devices', () async {
    final deck = await shared();
    final card = await addCard(a, deck, 'chat');
    await a.sync(account);
    await b.sync(account);
    // The web app's session: the same account, signed in on its own client.
    final web = SupabaseClient(
      url!,
      key!,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    clients.add(web);
    await web.auth.signInWithPassword(
      email: email,
      password: 'two-devices-password',
    );
    String time(DateTime at) => at.toUtc().toIso8601String();
    final reviewId = const Uuid().v4();
    final answeredAt = a.now.add(const Duration(days: 1));
    final toggledAt = answeredAt.add(const Duration(minutes: 1));
    const webFactor = 0.3;
    ReviewRow review(String rating) => ReviewRow(
      id: reviewId,
      cardId: card.id.value,
      rating: rating,
      reviewedAt: answeredAt,
      durationMs: 3000,
      fuzzFactor: webFactor,
      updatedAt: answeredAt,
      dirty: false,
    );
    Future<void> writeState(String rating, DateTime editedAt) async {
      final state = (await scheduler.fold([review(rating)], const []))!;
      await web.from('card_memories').upsert({
        'user_id': account.value,
        'card_id': card.id.value,
        'model': 7,
        'stability': state.stability,
        'stability_fast': state.stabilityFast,
        'difficulty': state.difficulty,
        'last_review': time(state.lastReview),
        'due': time(state.due),
        'review_count': 1,
        'updated_at': time(editedAt),
      }, onConflict: 'user_id,card_id');
    }

    // The rows web/src/features/study/record-answer.ts writes: an answer
    // inserts its review and upserts the card's state; a toggle moves the
    // rating where the server's edit is older, and upserts the state again.
    await web.from('reviews').upsert({
      'id': reviewId,
      'user_id': account.value,
      'card_id': card.id.value,
      'rating': 'good',
      'reviewed_at': time(answeredAt),
      'duration_ms': 3000,
      'fuzz_factor': webFactor,
      'updated_at': time(answeredAt),
    }, ignoreDuplicates: true);
    await writeState('good', answeredAt);
    await web
        .from('reviews')
        .update({'rating': 'again', 'updated_at': time(toggledAt)})
        .eq('id', reviewId)
        .lt('updated_at', time(toggledAt));
    await writeState('again', toggledAt);
    // Meanwhile B answers the card offline, a day after the web.
    b.now = answeredAt.add(const Duration(days: 1));
    await b.answer(card.id, 'good', fuzz: 0.7);
    final offline = (await b.stateOf(card.id))!;

    await a.sync(account);
    await b.sync(account);
    await a.sync(account);

    final union = (await a.foldOf(card.id))!;
    // Control: B's state before the sync left out the web's answer.
    expect(offline.stability, isNot(union.stability));
    for (final device in [a, b]) {
      final reviews = await device.db.select(device.db.reviews).get();
      expect(
        {for (final review in reviews) review.rating: review.fuzzFactor},
        {'again': webFactor, 'good': 0.7},
        reason: device.name,
      );
      final state = (await device.stateOf(card.id))!;
      expect(
        [state.stability, state.difficulty, state.due.millisecondsSinceEpoch],
        // The server answers with 15 digits of a number.
        [
          closeTo(union.stability, 1e-12),
          closeTo(union.difficulty, 1e-12),
          union.due.millisecondsSinceEpoch,
        ],
        reason: device.name,
      );
    }
  }, skip: skip);

  test('the model the server moves the account to, and back, reaches both '
      'devices, which hold and push the same memories under it and keep '
      'every due time', () async {
    final deck = await shared();
    final cards = [
      for (final front in ['chat', 'chien', 'oiseau'])
        await addCard(a, deck, front),
    ];
    for (final (index, card) in cards.indexed) {
      for (final rating in ['good', 'again', 'good'].skip(index)) {
        a.now = a.now.add(const Duration(days: 2));
        await a.answer(card.id, rating, fuzz: index / 4);
      }
    }
    await a.sync(account);
    await b.sync(account);

    // The server answers with 15 digits of a number.
    String? digits(num? value) => value?.toDouble().toStringAsPrecision(13);

    /// Each card's model, stabilities, difficulty and due time on [device].
    Future<Map<String, List<Object?>>> heldBy(Device device) async => {
      for (final row in await device.db.select(device.db.cardMemories).get())
        row.cardId: [
          row.model,
          digits(row.stability),
          digits(row.stabilityFast),
          digits(row.difficulty),
          row.due.millisecondsSinceEpoch,
        ],
    };
    Future<Map<String, List<Object?>>> stored() async => {
      for (final row in await clients.first.from('card_memories').select())
        row['card_id'] as String: [
          row['model'],
          digits(row['stability'] as num),
          digits(row['stability_fast'] as num?),
          digits(row['difficulty'] as num),
          DateTime.parse(row['due'] as String).millisecondsSinceEpoch,
        ],
    };
    final seven = await heldBy(a);
    expect({for (final held in seven.values) held.first}, {7});
    expect(await stored(), seven);

    for (final model in [6, 7]) {
      await psql(
        "select private.set_schedule_model('${account.value}', $model)",
      );
      await a.sync(account);
      await b.sync(account);

      final held = await heldBy(a);
      expect({for (final values in held.values) values.first}, {model});
      expect(
        {for (final MapEntry(:key, :value) in held.entries) key: value.last},
        {for (final MapEntry(:key, :value) in seven.entries) key: value.last},
        reason: 'the due times under FSRS-$model',
      );
      expect(await heldBy(b), held);
      expect(await stored(), held);
      if (model == 7) expect(held, seven);
    }
  }, skip: skip);

  test('a card the server holds in an old form is converted by '
      'private.migrate_card_markup, and a device that syncs holds it as text '
      'v3 and cloze v2, with its id and what it shows', () async {
    final deck = await shared();
    final cloze = const Uuid().v4();
    final text = const Uuid().v4();
    // A cloze of version 1 on two sides, and a 글 of version 2 in the frame
    // whose front reads as typed, not as markup.
    const clozeFront =
        r'$j$[{"type":"cloze","v":1,"payload":{"text":"___ is in France",'
        r'"answers":["Paris"]}}]$j$';
    const clozeBack =
        r'$j$[{"type":"text","v":1,"payload":{"text":"Paris is in France"}}]$j$';
    const textFront =
        r'$j$[{"type":"text","v":2,"id":"t","payload":{"front":"2 * 3",'
        r'"back":"six"}}]$j$';
    await psql(
      'insert into public.cards (id, user_id, deck_id, front, back, card_key, '
      'source, template, template_version, created_at, updated_at) values '
      "('$cloze', '${account.value}', '${deck.id.value}', $clozeFront::jsonb, "
      "$clozeBack::jsonb, 'k-cloze', 'manual', 'free', 1, now(), now()), "
      "('$text', '${account.value}', '${deck.id.value}', $textFront::jsonb, "
      "'[]'::jsonb, 'k-text', 'manual', 'free', 2, now(), now())",
    );
    await b.sync(account);

    Future<CardRow> stored(String id) => (b.db.select(
      b.db.cards,
    )..where((card) => card.id.equals(id))).getSingle();
    Object? block(String front) => (jsonDecode(front) as List<Object?>).single;
    // Control: B holds both as the server wrote them, below this build's
    // versions.
    expect((block((await stored(cloze)).front)! as Map)['v'], 1);
    expect((block((await stored(text)).front)! as Map)['v'], 2);

    expect(await psql('select private.migrate_card_markup()'), '2');
    await b.sync(account);

    final clozeBlock = block((await stored(cloze)).front)! as Map;
    expect(
      [clozeBlock['type'], clozeBlock['v'], clozeBlock['payload']],
      [
        'cloze',
        2,
        {'text': '{{c1::Paris}} is in France'},
      ],
    );
    final textBlock = block((await stored(text)).front)! as Map;
    expect(
      [textBlock['type'], textBlock['v'], textBlock['id']],
      ['text', 3, 't'],
    );
    expect(textBlock['payload'], {'front': r'2 \* 3', 'back': 'six'});

    final cards = {
      for (final card in await b.deck.listCards(deck.id)) card.id.value: card,
    };
    expect(cards.keys, {cloze, text});
    expect(cards[cloze]!.front.single, isA<ClozeContent>());
    expect(plainText(cards[cloze]!.front), 'Paris is in France');
    expect(plainText(cards[text]!.front), '2 * 3');
    expect(cellsOf(cards[text]!), const [
      TextCell(front: r'2 \* 3', back: 'six', id: 't'),
    ]);
  }, skip: skip);

  /// Runs the server's tombstone purge as if the mark it purges below, the
  /// revision sequence's value now, had been taken 90 days ago; returns the
  /// horizon it stored.
  Future<int> purgeBelowNow() async {
    final result = await Process.run('docker', [
      'exec',
      db!,
      'psql',
      '-U',
      'postgres',
      '-d',
      'postgres',
      '-v',
      'ON_ERROR_STOP=1',
      '-Atc',
      'insert into private.revision_marks (taken_at, revision) '
          "select now() - interval '90 days', last_value from private.revision; "
          'select private.purge_tombstones(); '
          'select revision from private.sync_horizon',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return int.parse((result.stdout as String).trim().split('\n').last);
  }

  test('a device below the horizon rebuilds: a purged card goes, and a '
      'studied one stays stripped with its review', () async {
    final deck = await shared();
    final gone = await addCard(a, deck, 'gone');
    final studied = await addCard(a, deck, 'studied');
    await addCard(a, deck, 'kept');
    await a.answer(studied.id, 'good');
    await a.sync(account);
    await b.sync(account);
    await a.deck.deleteCard(gone.id);
    await a.deck.deleteCard(studied.id);
    await a.sync(account);

    // B stays offline while the server purges past a mark above A's deletes.
    final horizon = await purgeBelowNow();
    final cursors = await b.store.cursors();
    expect(cursors.cardsRevision, inInclusiveRange(1, horizon - 1));
    // Control: B still shows both cards A deleted.
    expect(
      (await b.deck.listCards(deck.id)).map((card) => plainText(card.front)),
      unorderedEquals(['gone', 'studied', 'kept']),
    );

    await b.sync(account);

    expect(
      (await b.deck.listCards(deck.id)).map((card) => plainText(card.front)),
      ['kept'],
    );
    Future<CardRow?> row(CardId id) => (b.db.select(
      b.db.cards,
    )..where((card) => card.id.equals(id.value))).getSingleOrNull();
    expect(await row(gone.id), isNull);
    final stripped = (await row(studied.id))!;
    expect([stripped.front, stripped.back, stripped.cardKey], ['[]', '[]', '']);
    expect(stripped.deletedAt, isNotNull);
    final reviews = await (b.db.select(
      b.db.reviews,
    )..where((review) => review.cardId.equals(studied.id.value))).get();
    expect(reviews.map((review) => review.rating), ['good']);
  }, skip: skip);

  test('equal-key cards from both devices both survive', () async {
    final deck = await shared();
    await addCard(a, deck, 'chat');
    await addCard(b, deck, 'Chat');

    await a.sync(account);
    await b.sync(account);
    await a.sync(account);

    for (final device in [a, b]) {
      final cards = await device.deck.listCards(deck.id);
      expect(cards, hasLength(2), reason: device.name);
      expect(cards.map((card) => card.cardKey.value).toSet(), {'chat'});
    }
  }, skip: skip);

  test('the daily study minutes set on A reach B, the later edit wins on both, and each device reads them offline', () async {
    a.now = a.now.add(const Duration(minutes: 1));
    b.now = b.now.add(const Duration(minutes: 2));
    await storeDailyMinutes(a.db, 45, at: a.now);
    await storeDailyMinutes(b.db, 15, at: b.now);

    // A pushes first; B's later edit then reaches the server and wins.
    await a.sync(account);
    await b.sync(account);
    await a.sync(account);

    for (final device in [a, b]) {
      expect(await device.study.dailyMinutes(), 15, reason: device.name);
      expect(await device.store.hasUnsynced(), isFalse, reason: device.name);
    }
    // Control: an older edit on A, synced after, changes neither.
    await storeDailyMinutes(
      a.db,
      60,
      at: b.now.subtract(const Duration(seconds: 30)),
    );
    await a.sync(account);
    await b.sync(account);
    expect(await b.study.dailyMinutes(), 15);
    expect(await a.study.dailyMinutes(), 15);
  }, skip: skip);

  test("a study day's goal is left out by the server before the first day it keeps, and holds back no answer", () async {
    firstGoalDay = DateTime.utc(2026, 10);
    addTearDown(() => firstGoalDay = shippedGoalDay);
    final deck = await shared();
    final card = await addCard(a, deck, 'chat');
    await a.answer(card.id, 'good');
    await storeGoal(
      a.db,
      DayGoal.counted(
        date: DateTime.utc(2026, 10, 15),
        goal: 1,
        finished: 1,
        met: true,
      ),
      at: a.now,
    );

    await a.sync(account);
    await b.sync(account);

    expect(await b.stateOf(card.id), isNotNull);
    expect(await a.store.unsyncedStudyGoals(), hasLength(1));
    expect(await b.db.select(b.db.studyGoals).get(), isEmpty);
  }, skip: skip);
}
