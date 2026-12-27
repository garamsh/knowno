import 'dart:async';
import 'dart:convert';
import 'dart:io' show IOException;

import 'package:http/http.dart' as http;

import '../../deck/deck.dart';
import '../../media/media.dart';
import 'failure.dart';
import 'refinement.dart';

/// The most sets one request may name.
const maxRefineSets = 50;

/// How long an answer is waited for: the service ends one after 90 seconds.
const _wait = Duration(seconds: 100);

/// Sends cards with what to do to them, and returns what became of them.
abstract interface class RefineClient {
  /// Does [ask] to [cards], new ones of [sets], at least one and up to
  /// [maxRefineSets], or, with [sets] null, a note's. Resolves to null once
  /// [cancel] completes before the answer arrives. Throws a [RefineFailure]
  /// for each refusal.
  Future<Refinement?> refine(
    List<List<Cell>> cards,
    RefineAsk ask, {
    required List<String>? sets,
    required Future<void> cancel,
  });

  /// What the user may refine, with the use of [sets] when given; null when it
  /// cannot be read or the service names none, which is to be taken as not
  /// open.
  Future<RefineAllowance?> allowance({List<String>? sets});
}

/// Calls the deployed function over HTTP with the signed-in user's token.
final class HttpRefineClient implements RefineClient {
  HttpRefineClient(
    this._http, {
    required this.functionUrl,
    required this.accessToken,
    required this.readAllowance,
    required this.newId,
  });

  final http.Client _http;

  /// The function's URL, `<supabase url>/functions/v1/assistant/refine`.
  final Uri functionUrl;

  /// The current session's access token, or null when signed out.
  final Future<String?> Function() accessToken;

  /// Calls `public.refinement_allowance(set_ids)` and resolves to its rows as
  /// PostgREST answers them.
  final Future<Object?> Function(List<String>? sets) readAllowance;

  /// Names each card sent, and each 칸 that has no id yet, with a new UUID.
  final String Function() newId;

  @override
  Future<RefineAllowance?> allowance({List<String>? sets}) async {
    final Object? rows;
    try {
      rows = await readAllowance(sets);
    } on Exception {
      return null;
    }
    return parseRefineAllowance(rows);
  }

  @override
  Future<Refinement?> refine(
    List<List<Cell>> cards,
    RefineAsk ask, {
    required List<String>? sets,
    required Future<void> cancel,
  }) async {
    final token = await accessToken();
    if (token == null) throw const RefineSignInRequired();
    final ids = [for (final _ in cards) newId()];
    final expired = Completer<void>();
    final timer = Timer(_wait, expired.complete);
    final request = http.AbortableRequest(
      'POST',
      functionUrl,
      abortTrigger: Future.any([cancel, expired.future]),
    );
    request.headers['authorization'] = 'Bearer $token';
    request.headers['content-type'] = 'application/json';
    request.body = jsonEncode({
      'set_ids': ?sets,
      'cards': [
        for (final (index, cells) in cards.indexed)
          {
            'id': ids[index],
            'blocks': jsonDecode(encodeCells(cells, newId: newId)),
          },
      ],
      'ask': switch (ask) {
        MakeEasier() => {'kind': 'easier'},
        MakeShorter() => {'kind': 'shorter'},
        SplitUp() => {'kind': 'split'},
        MakeMore() => {'kind': 'more'},
        InWords(:final text) => {'kind': 'text', 'text': text},
      },
      if (ask case MakeMore(:final material))
        'material': switch (material) {
          TextMaterial(:final text) => {'kind': 'text', 'text': text},
          PhotoMaterial(:final jpeg) => {
            'kind': 'photo',
            'image': base64Encode(jpeg),
          },
        },
    });
    final http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request));
    } on http.RequestAbortedException {
      if (expired.isCompleted) throw const RefineTimedOut();
      return null;
    } on http.ClientException catch (cause) {
      throw RefineOffline(cause);
    } on IOException catch (cause) {
      // A failed TLS handshake, among others, comes as it is.
      throw RefineOffline(cause);
    } finally {
      timer.cancel();
    }
    return parseRefinement(
      response.statusCode,
      response.body,
      ids: ids,
      cards: cards,
    );
  }
}

/// What a `200` [body] says became of [cards], sent under [ids], or the
/// failure [status] means.
Refinement parseRefinement(
  int status,
  String body, {
  required List<String> ids,
  required List<List<Cell>> cards,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    // A gateway's own answer.
    throw RefineServiceFailed('HTTP $status without JSON');
  }
  final fields = decoded is Map<String, Object?>
      ? decoded
      : const <String, Object?>{};
  if (status == 200) return _Answer(ids, cards).read(fields);
  throw switch ((status, fields['error'])) {
    (401, _) => const RefineSignInRequired(),
    (403, 'suspended') => const RefineSuspended(),
    (403, 'not_open') => const RefineNotOpen(),
    (403, 'plan_required') => const RefineNeedsPlan(),
    (404, 'set_not_found') => const RefineSetExpired(),
    (413, _) => RefineTooLarge(
      part: switch (fields['what']) {
        'cards' => RefinePart.cards,
        'card_text' => RefinePart.cardText,
        'ask' => RefinePart.ask,
        'material' => RefinePart.material,
        _ => null,
      },
      max: switch (fields['max']) {
        final int max => max,
        _ => null,
      },
    ),
    (422, 'no_changes') => const NothingToRefine(),
    (429, 'refine_limit') => switch (fields) {
      {'limit': final int limit, 'used': final int used} => RefineLimitReached(
        limit: limit,
        used: used,
      ),
      _ => const RefineServiceFailed('refine_limit without its numbers'),
    },
    (429, 'rate_limited') => const RefineRateLimited(),
    (429, 'month_limit') => const RefineMonthLimitReached(),
    (429, 'busy') => const RefineBusy(),
    (502, 'model_error') => const RefineModelFailed(),
    (503, _) => const RefineUnavailable(),
    _ => RefineServiceFailed('HTTP $status'),
  };
}

/// Reads a `200` against the cards it answers.
final class _Answer {
  _Answer(List<String> ids, this._cards)
    : _places = {for (final (index, id) in ids.indexed) id: index};

  final Map<String, int> _places;
  final List<List<Cell>> _cards;

  Refinement read(Map<String, Object?> fields) {
    final changed = <int, List<Cell>>{};
    for (final card in _list(fields['changed'])) {
      final place = _place(card['id']);
      final cells = _cells(card['blocks']);
      if (!_media(cells).containsAll(_media(_cards[place]))) {
        throw const RefineServiceFailed('a changed card lost a photo or sound');
      }
      changed[place] = cells;
    }
    final removed = _placesIn(fields['removed']);
    if (removed.any((place) => _media(_cards[place]).isNotEmpty)) {
      throw const RefineServiceFailed(
        'a card with a photo or sound is removed',
      );
    }
    return Refinement(
      changed: changed,
      added: [
        for (final card in _list(fields['added']))
          (
            from: switch (card['from']) {
              null => null,
              final from => _place(from),
            },
            cells: _cells(card['blocks']),
          ),
      ],
      removed: removed,
      notDone: _placesIn(fields['not_done']),
      use: switch (fields['refines']) {
        null => null,
        {'limit': final int? limit, 'used': final int used} => (
          limit: limit,
          used: used,
        ),
        _ => throw const RefineServiceFailed('refines is not its numbers'),
      },
    );
  }

  static Set<MediaId> _media(List<Cell> cells) {
    final (:front, :back) = sidesOf(cells);
    return mediaOf([...front, ...back]);
  }

  static List<Map<String, Object?>> _list(Object? cards) => switch (cards) {
    final List<Object?> cards
        when cards.every((c) => c is Map<String, Object?>) =>
      cards.cast(),
    _ => throw const RefineServiceFailed('a list of cards is not one'),
  };

  int _place(Object? id) =>
      _places[id] ??
      (throw const RefineServiceFailed('it names a card that was not sent'));

  Set<int> _placesIn(Object? ids) => switch (ids) {
    final List<Object?> ids => {for (final id in ids) _place(id)},
    _ => throw const RefineServiceFailed('a list of ids is not one'),
  };

  /// A card's [blocks] as 칸 a deck takes.
  static List<Cell> _cells(Object? blocks) {
    try {
      final cells = decodeCells(jsonEncode(blocks));
      if (cells.isNotEmpty && frameProblem(cells) == null) return cells;
    } on FormatException {
      // Refused below, as a card no deck takes is.
    }
    throw const RefineServiceFailed("a card's blocks are not one");
  }
}

/// The allowance `refinement_allowance()`'s [rows] hold: one row of `open`,
/// `notes`, a `set_limit` and a `used`; null for anything else.
RefineAllowance? parseRefineAllowance(Object? rows) => switch (rows) {
  [
    {
      'open': final bool open,
      'notes': final bool notes,
      'set_limit': final int? setLimit,
      'used': final int? used,
    },
  ] =>
    (open: open, notes: notes, setLimit: setLimit, used: used),
  _ => null,
};

/// The URL cards are refined at for the project whose PostgREST URL is
/// [restUrl], as `extractCardsUrl` finds its own. Throws [ArgumentError] for a
/// URL that is not one.
Uri refineUrl(String restUrl) {
  const rest = '/rest/v1';
  if (!restUrl.endsWith(rest)) {
    throw ArgumentError.value(restUrl, 'restUrl', 'does not end in $rest');
  }
  final project = restUrl.substring(0, restUrl.length - rest.length);
  return Uri.parse('$project/functions/v1/assistant/refine');
}
