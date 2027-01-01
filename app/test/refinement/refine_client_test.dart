import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/media/media.dart';
import 'package:knowno/refinement/refinement.dart';

final _url = Uri.parse(
  'https://project.supabase.co/functions/v1/assistant/refine',
);

const _card = [TextCell(front: '삼투압', back: '반투막을 지나는 물의 압력', id: 'b1')];
const _other = [TextCell(front: '확산', back: '농도가 고르게 퍼짐', id: 'b2')];

/// A card of a photo beside its text.
const _pictured = [
  TextCell(front: '잎', back: '광합성을 한다', id: 'b3'),
  PlacedCell(
    ImageContent(
      media: MediaId('photo1'),
      width: 4,
      height: 3,
      boxes: [],
      rest: {},
    ),
    CellSide.front,
    id: 'b4',
  ),
];

/// A client over [handler] whose nth new id is `id<n>`.
HttpRefineClient _client(
  MockClientHandler handler, {
  String? token = 'user-token',
  Future<Object?> Function(List<String>? sets)? readAllowance,
}) {
  var next = 0;
  return HttpRefineClient(
    MockClient(handler),
    functionUrl: _url,
    accessToken: () async => token,
    readAllowance: readAllowance ?? (_) async => null,
    newId: () => 'id${next++}',
  );
}

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

/// The 칸 list of one 글, as the function sends it.
List<Object?> _text(String front, String back) => [
  {
    'type': 'text',
    'v': 3,
    'id': 'new',
    'payload': {'front': front, 'back': back},
  },
];

Map<String, Object?> _answer({
  List<Object?> changed = const [],
  List<Object?> added = const [],
  List<Object?> removed = const [],
  List<Object?> notDone = const [],
  Object? refines = const {'limit': 10, 'used': 3},
}) => {
  'changed': changed,
  'added': added,
  'removed': removed,
  'not_done': notDone,
  'refines': refines,
};

Future<Refinement?> _refine(
  HttpRefineClient client, {
  List<List<Cell>> cards = const [_card, _other],
  RefineAsk ask = const MakeShorter(),
  List<String>? sets = const ['set1'],
  Future<void>? cancel,
}) => client.refine(
  cards,
  ask,
  sets: sets,
  cancel: cancel ?? Completer<void>().future,
);

/// The body a refinement of [ask] sends.
Future<Map<String, Object?>> _sent(
  RefineAsk ask, {
  List<String>? sets = const ['set1'],
}) async {
  late http.Request sent;
  await _refine(
    _client((request) async {
      sent = request;
      return _json(200, _answer());
    }),
    ask: ask,
    sets: sets,
  );
  expect(sent.method, 'POST');
  expect(sent.url, _url);
  expect(sent.headers['authorization'], 'Bearer user-token');
  return jsonDecode(sent.body) as Map<String, Object?>;
}

void main() {
  test("sends each card's 칸 as a deck stores them, under an id of its own, "
      'with the sets and the ask', () async {
    final body = await _sent(const MakeShorter(), sets: ['set1', 'set2']);

    expect(body, {
      'set_ids': ['set1', 'set2'],
      'cards': [
        {
          'id': 'id0',
          'blocks': [
            {
              'type': 'text',
              'v': 3,
              'id': 'b1',
              'payload': {'front': '삼투압', 'back': '반투막을 지나는 물의 압력'},
            },
          ],
        },
        {
          'id': 'id1',
          'blocks': [
            {
              'type': 'text',
              'v': 3,
              'id': 'b2',
              'payload': {'front': '확산', 'back': '농도가 고르게 퍼짐'},
            },
          ],
        },
      ],
      'ask': {'kind': 'shorter'},
    });
  });

  test("names no set for a note's cards", () async {
    expect(
      (await _sent(const MakeShorter(), sets: null)).keys,
      isNot(contains('set_ids')),
    );
  });

  test(
    'each ask is sent as its kind, and only more with its material',
    () async {
      for (final (ask, kind, material) in [
        (const MakeShorter(), {'kind': 'shorter'}, null),
        (const SplitUp(), {'kind': 'split'}, null),
        (const InWords('영어도 써 줘'), {'kind': 'text', 'text': '영어도 써 줘'}, null),
        (
          const MakeMore(TextMaterial('광합성은 …')),
          {'kind': 'more'},
          {'kind': 'text', 'text': '광합성은 …'},
        ),
        (
          MakeMore(PhotoMaterial(Uint8List.fromList([1, 2, 3]))),
          {'kind': 'more'},
          {'kind': 'photo', 'image': 'AQID'},
        ),
      ]) {
        final body = await _sent(ask);
        expect(body['ask'], kind);
        expect(body['material'], material, reason: '$kind');
      }
    },
  );

  test(
    'names what became of each card by its place among those sent',
    () async {
      final answer = await _refine(
        _client(
          (_) async => _json(
            200,
            _answer(
              changed: [
                {
                  'id': 'id1',
                  'blocks': _text('확산', '퍼짐'),
                  'kept_media': <Object>[],
                },
              ],
              added: [
                {'id': 'n1', 'from': 'id1', 'blocks': _text('확산 2', '둘')},
                {'id': 'n2', 'from': null, 'blocks': _text('새 카드', '셋')},
              ],
              removed: ['id0'],
              notDone: ['id0'],
            ),
          ),
        ),
      );

      expect(answer!.changed, {
        1: [const TextCell(front: '확산', back: '퍼짐')],
      });
      expect(answer.added.map((card) => card.from), [1, null]);
      expect(answer.added.map((card) => card.cells.single), [
        const TextCell(front: '확산 2', back: '둘'),
        const TextCell(front: '새 카드', back: '셋'),
      ]);
      expect(answer.removed, {0});
      expect(answer.notDone, {0});
      expect(answer.use, (limit: 10, used: 3));
    },
  );

  test(
    'a limit the plan does not set reads as none, and a note counts no use',
    () async {
      Future<RefineUse?> use(Object? refines) async => (await _refine(
        _client((_) async => _json(200, _answer(refines: refines))),
      ))!.use;

      expect(await use({'limit': null, 'used': 4}), (limit: null, used: 4));
      expect(await use(null), isNull);
    },
  );

  test("an answer that loses a card's photo is refused, and one that keeps it "
      'is not', () async {
    Future<Refinement?> changedTo(List<Object?> blocks) => _refine(
      _client(
        (_) async => _json(
          200,
          _answer(
            changed: [
              {'id': 'id0', 'blocks': blocks},
            ],
          ),
        ),
      ),
      cards: [_pictured],
    );
    final kept = [
      ..._text('잎', '빛으로 양분을 만든다'),
      (jsonDecode(encodeCells(_pictured, newId: () => 'x'))
          as List<Object?>)[1],
    ];

    expect((await changedTo(kept))!.changed[0], hasLength(2));
    await expectLater(
      changedTo(_text('잎', '빛으로 양분을 만든다')),
      throwsA(isA<RefineServiceFailed>()),
    );
    await expectLater(
      _refine(
        _client((_) async => _json(200, _answer(removed: ['id0']))),
        cards: [_pictured],
      ),
      throwsA(isA<RefineServiceFailed>()),
    );
  });

  test('an answer outside the contract is a service failure', () async {
    for (final body in <Object>[
      <Object>[],
      {'changed': <Object>[]},
      _answer(
        changed: [
          {'id': 'not sent', 'blocks': _text('a', 'b')},
        ],
      ),
      _answer(removed: ['not sent']),
      _answer(
        changed: [
          {'id': 'id0', 'blocks': _text('a', '')},
        ],
      ),
      _answer(
        added: [
          {'id': 'n', 'from': null, 'blocks': <Object>[]},
        ],
      ),
      _answer(refines: 3),
    ]) {
      await expectLater(
        _refine(_client((_) async => _json(200, body))),
        throwsA(isA<RefineServiceFailed>()),
        reason: '$body',
      );
    }
  });

  test('each refusal the contract names maps to its failure', () async {
    for (final (status, body, failure)
        in <(int, Map<String, Object?>, Matcher)>[
          (401, {'error': 'unauthenticated'}, isA<RefineSignInRequired>()),
          (403, {'error': 'suspended'}, isA<RefineSuspended>()),
          (403, {'error': 'not_open'}, isA<RefineNotOpen>()),
          (403, {'error': 'plan_required'}, isA<RefineNeedsPlan>()),
          (403, {'error': 'another'}, isA<RefineServiceFailed>()),
          (404, {'error': 'set_not_found'}, isA<RefineSetExpired>()),
          (
            413,
            {'error': 'too_large', 'what': 'card_text', 'max': 20000},
            isA<RefineTooLarge>()
                .having((f) => f.part, 'part', RefinePart.cardText)
                .having((f) => f.max, 'max', 20000),
          ),
          (
            413,
            {'error': 'too_large'},
            isA<RefineTooLarge>()
                .having((f) => f.part, 'part', isNull)
                .having((f) => f.max, 'max', isNull),
          ),
          (422, {'error': 'no_changes'}, isA<NothingToRefine>()),
          (
            429,
            {'error': 'refine_limit', 'limit': 10, 'used': 10},
            isA<RefineLimitReached>()
                .having((f) => f.limit, 'limit', 10)
                .having((f) => f.used, 'used', 10),
          ),
          (429, {'error': 'refine_limit'}, isA<RefineServiceFailed>()),
          (429, {'error': 'rate_limited'}, isA<RefineRateLimited>()),
          (429, {'error': 'month_limit'}, isA<RefineMonthLimitReached>()),
          (429, {'error': 'busy'}, isA<RefineBusy>()),
          (502, {'error': 'model_error'}, isA<RefineModelFailed>()),
          (503, {'error': 'unavailable'}, isA<RefineUnavailable>()),
          (503, {'error': 'not_configured'}, isA<RefineUnavailable>()),
          (400, {'error': 'bad_request'}, isA<RefineServiceFailed>()),
        ]) {
      await expectLater(
        _refine(_client((_) async => _json(status, body))),
        throwsA(failure),
        reason: '$status $body',
      );
    }
    await expectLater(
      _refine(_client((_) async => http.Response('<html>', 502))),
      throwsA(isA<RefineServiceFailed>()),
      reason: "a gateway's page",
    );
  });

  test(
    'without a session nothing is sent, and without a network it is offline',
    () async {
      var sent = 0;
      final signedOut = _client((_) async {
        sent++;
        return _json(200, _answer());
      }, token: null);
      await expectLater(
        _refine(signedOut),
        throwsA(isA<RefineSignInRequired>()),
      );
      expect(sent, 0);
      await expectLater(
        _refine(_client((_) async => throw http.ClientException('no network'))),
        throwsA(isA<RefineOffline>()),
      );
      await expectLater(
        _refine(_client((_) async => throw const HandshakeException('no'))),
        throwsA(isA<RefineOffline>()),
      );
    },
  );

  testWidgets('a cancel returns nothing, and an answer not there after 100 s '
      'is timed out', (tester) async {
    /// Ends once the request is aborted, as the platform's client does.
    HttpRefineClient hanging() => HttpRefineClient(
      MockClient.streaming((request, _) async {
        await (request as http.Abortable).abortTrigger;
        throw http.RequestAbortedException(_url);
      }),
      functionUrl: _url,
      accessToken: () async => 'user-token',
      readAllowance: (_) async => null,
      newId: () => 'id',
    );
    final cancel = Completer<void>();
    Object? cancelled = 'waiting';
    unawaited(
      _refine(hanging(), cancel: cancel.future).then((a) => cancelled = a),
    );
    Object? timedOut;
    unawaited(
      _refine(hanging())
          .then<void>((_) {}, onError: (Object e) => timedOut = e),
    );

    cancel.complete();
    await tester.pump(const Duration(seconds: 99));
    expect(cancelled, isNull);
    expect(timedOut, isNull, reason: 'the service may still answer');
    await tester.pump(const Duration(seconds: 1));
    expect(timedOut, isA<RefineTimedOut>());
  });

  test('the allowance reads its one row for the sets asked about, and anything '
      'else as none', () async {
    List<String>? asked;
    Future<RefineAllowance?> read(Object? rows) => _client(
      (_) async => _json(200, _answer()),
      readAllowance: (sets) async {
        asked = sets;
        return rows;
      },
    ).allowance(sets: ['set1']);

    expect(
      await read([
        {'open': true, 'notes': false, 'set_limit': 10, 'used': 2},
      ]),
      (open: true, notes: false, setLimit: 10, used: 2),
    );
    expect(asked, ['set1']);
    expect(
      await read([
        {'open': true, 'notes': true, 'set_limit': null, 'used': null},
      ]),
      (open: true, notes: true, setLimit: null, used: null),
    );
    expect(await read(<Object>[]), isNull);
    expect(await read(null), isNull);
    expect(
      await _client(
        (_) async => _json(200, _answer()),
        readAllowance: (_) async => throw http.ClientException('no network'),
      ).allowance(),
      isNull,
    );
  });

  test('cards go in lists of 100 and of 20,000 characters, those of one item '
      'never apart', () {
    List<int> sizes(int items, List<List<Cell>> cards) => [
      for (final batch in refineBatches([
        for (var i = 0; i < items; i++) i,
      ], (_) => cards))
        batch.length,
    ];
    final long = [TextCell(front: 'a' * 6000, back: 'b' * 3000)];

    expect(sizes(100, [_card]), [100]);
    expect(sizes(101, [_card]), [100, 1]);
    expect(sizes(67, [_card, _other, _card]), [33, 33, 1]);
    expect(sizes(3, [long]), [2, 1]);
    expect(
      sizes(2, [
        [TextCell(front: 'a' * 30000)],
      ]),
      [1, 1],
      reason: 'one too long is alone, for the service to refuse',
    );
    expect(sizes(0, [_card]), isEmpty);
  });

  test("the function's URL is beside the PostgREST URL's", () {
    expect(refineUrl('https://project.supabase.co/rest/v1'), _url);
    expect(() => refineUrl('https://project.supabase.co'), throwsArgumentError);
  });
}
