import 'dart:convert';
import 'dart:math' show max, min;

import 'package:flutter/foundation.dart' show immutable;
import 'package:http/http.dart' as http;

import '../../deck/deck.dart';
import 'failure.dart';
import 'photo.dart';
import 'unread_place.dart';

/// The most characters (code points) a card's topic has.
const maxTopicChars = 60;

/// What a card was read from: an entry of a vocabulary page, or a point of
/// notes.
enum CardKind { vocabulary, note }

/// What a card asks: a named concept and its statement, a line with blanks
/// and what fills each, a printed sentence with a word to judge, or a whole
/// table with the cells to recall as blanks.
enum CardType { concept, cloze, identify, table }

/// Something else the page prints for a vocabulary entry, under its own
/// label, such as 유의어.
final class Extra {
  const Extra({required this.label, required this.text});

  final String label;
  final String text;
}

/// A card the model read off the page, before the user reviews it: its
/// headword or concept, the topic of the page it belongs to, and the fields of
/// its kind. A vocabulary card has its [senses] in page order, and [extras]
/// and a [pronunciation] when the page prints them; a note has its [answer].
final class CandidateCard {
  const CandidateCard({
    required this.front,
    required this.answer,
    required this.topic,
    this.kind = CardKind.note,
    this.type = CardType.concept,
    this.senses = const [],
    this.extras = const [],
    this.pronunciation,
    this.examples = const [],
    this.wholeFront,
  });

  final String front;

  /// A note's answer; on a vocabulary card, the answer the function composed
  /// from its senses.
  final String answer;

  final CardKind kind;
  final CardType type;
  final List<CardSense> senses;
  final List<Extra> extras;
  final String? pronunciation;

  /// The examples the page prints for the card; empty when it prints none.
  final List<String> examples;

  /// The part of the page the card comes from, such as "모음조화".
  final String topic;

  /// A table or cloze card's front as content blocks, drawn whole (ADR
  /// 0068): a cloze of [front] and its answers, or [front] as the table's
  /// name above its table. Null for every other card.
  final List<Content>? wholeFront;
}

/// What the user's plan lets through.
@immutable
final class ExtractionAllowance {
  const ExtractionAllowance({
    required this.limit,
    required this.period,
    required this.used,
    this.photosAtOnce = defaultPhotosAtOnce,
    this.pdf,
  });

  /// How many photos are picked at once where the server does not say.
  static const defaultPhotosAtOnce = 10;

  /// The photos let through a [period]; null when no limit applies to the user
  /// (스페셜, which every admin is on; ADR 0177).
  final int? limit;
  final LimitPeriod period;

  /// The photos counted in the current [period].
  final int used;

  /// The most photos the plan takes in one pick.
  final int photosAtOnce;

  /// What the plan takes of a PDF; null while making cards of one is closed to
  /// the user, or the server does not say.
  final ({int pagesAtOnce, int megabytes})? pdf;

  /// The photos left in the [period]; null when no limit applies.
  int? get left => switch (limit) {
    final limit? => max(0, limit - used),
    null => null,
  };

  /// Whether the [period] has no photo left.
  bool get usedUp => left == 0;

  /// Whether the plan makes cards of one photo at a time, as the free one does.
  bool get single => photosAtOnce == 1 || limit == 1;

  /// How many photos may be picked now.
  int get pickable => min(photosAtOnce, left ?? photosAtOnce);

  /// How many pages of a PDF may be chosen now; a page counts as a photo.
  int get pickablePages {
    final most = pdf?.pagesAtOnce ?? 0;
    return min(most, left ?? most);
  }

  @override
  bool operator ==(Object other) =>
      other is ExtractionAllowance &&
      other.limit == limit &&
      other.period == period &&
      other.used == used &&
      other.photosAtOnce == photosAtOnce &&
      other.pdf == pdf;

  @override
  int get hashCode => Object.hash(limit, period, used, photosAtOnce, pdf);
}

/// The cards one request read off a page, and the [cursor] to send back with
/// the same photo to read on; null once the page is read to its end, or
/// when the function lets it go no further (ADR 0138). [setId] names the set the
/// cards are of, which refining them takes; null where the function gives none,
/// and the cards are then not refined. [cut] says that more of the page was left
/// unread and will not be read, however often it is sent. [unread] is what a photo's first request
/// could not read, the most important first; empty is no promise that the whole
/// page was read.
typedef Extracted = ({
  List<CandidateCard> cards,
  String? cursor,
  String? setId,
  List<UnreadPlace> unread,
  bool cut,
});

/// Sends a photo to `extract-cards` and returns the cards it found.
abstract interface class ExtractionClient {
  /// The cards on [photo]'s page, read on from [cursor] when given, or null
  /// once [cancel] completes before the answer arrives. Throws a
  /// [PhotoImportFailure] for each refusal; a [cursor] the function no longer
  /// takes (`410`) is a [ServiceFailed].
  Future<Extracted?> extract(
    JpegPhoto photo, {
    String? cursor,
    required Future<void> cancel,
  });

  /// The current period's allowance, or null when it cannot be read, offline
  /// among other cases; each photo's own refusal then says when the limit is
  /// reached.
  Future<ExtractionAllowance?> allowance();
}

/// Calls the deployed function over HTTP with the signed-in user's token.
final class HttpExtractionClient implements ExtractionClient {
  HttpExtractionClient(
    this._http, {
    required this.functionUrl,
    required this.accessToken,
    required this.readAllowance,
  });

  /// Calls `public.extraction_allowance()` and resolves to its rows as
  /// PostgREST answers them.
  final Future<Object?> Function() readAllowance;

  @override
  Future<ExtractionAllowance?> allowance() async {
    final Object? rows;
    try {
      rows = await readAllowance();
    } on Exception {
      return null;
    }
    return parseAllowance(rows);
  }

  final http.Client _http;

  /// The function's URL, `<supabase url>/functions/v1/extract-cards`.
  final Uri functionUrl;

  /// The current session's access token, or null when signed out.
  final Future<String?> Function() accessToken;

  @override
  Future<Extracted?> extract(
    JpegPhoto photo, {
    String? cursor,
    required Future<void> cancel,
  }) => _send(
    {'image': base64Encode(photo.bytes), 'unread': true},
    cursor: cursor,
    cancel: cancel,
  );

  /// Posts [source], a photo or a text, read on from [cursor].
  Future<Extracted?> _send(
    Map<String, Object> source, {
    required String? cursor,
    required Future<void> cancel,
  }) async {
    final token = await accessToken();
    if (token == null) throw const SignInRequired();
    final request = http.AbortableRequest(
      'POST',
      functionUrl,
      abortTrigger: cancel,
    );
    request.headers['authorization'] = 'Bearer $token';
    request.headers['content-type'] = 'application/json';
    request.body = jsonEncode({...source, 'cursor': ?cursor});
    final http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request));
    } on http.RequestAbortedException {
      return null;
    } on http.ClientException catch (cause) {
      throw ExtractionOffline(cause);
    }
    return parseExtraction(
      response.statusCode,
      response.body,
      resumed: cursor != null,
      retryAfter: response.headers['retry-after'],
    );
  }
}

/// The cards a `200` [body] holds with its cursor, or the failure [status]
/// means, per the contract in `docs/architecture/ai-extraction.md`. A
/// [resumed] request, one that sent a cursor, may answer no card: the page
/// ended where the cursor left off. [retryAfter] is the header of that name.
Extracted parseExtraction(
  int status,
  String body, {
  bool resumed = false,
  String? retryAfter,
}) => switch (status) {
  200 => _parseCards(body, resumed: resumed),
  401 => throw const SignInRequired(),
  403 when _errorCode(body) == 'suspended' =>
    throw const AccountSuspendedFailure(),
  413 || 415 => throw PhotoRefused(status),
  422 => throw NoCardsFound(unread: unreadPlaces(_fields(body)['unread'])),
  429 => switch (_photoLimit(body)) {
    final reached? => throw reached,
    null => throw const ServiceFailed('HTTP 429 without a photo limit'),
  },
  502 => throw const ModelFailed(),
  503 when _errorCode(body) == 'unavailable' =>
    throw const ExtractionUnavailable(),
  503 when _errorCode(body) == 'busy' => throw ExtractionBusy(
    _wait(retryAfter),
  ),
  _ => throw ServiceFailed('HTTP $status'),
};

/// The wait a `Retry-After` of [seconds] asks for: 10 seconds where it names
/// none, and never more than 30.
Duration _wait(String? seconds) => switch (int.tryParse(seconds ?? '')) {
  final asked? when asked > 0 => Duration(seconds: min(asked, 30)),
  _ => const Duration(seconds: 10),
};

/// The `error` code a refusal's [body] names, or null when it names none.
String? _errorCode(String body) => switch (_fields(body)['error']) {
  final String code => code,
  _ => null,
};

/// The fields of a refusal's [body]; none when it is not a JSON object.
Map<String, Object?> _fields(String body) {
  try {
    return switch (jsonDecode(body)) {
      final Map<String, Object?> fields => fields,
      _ => const {},
    };
  } on FormatException {
    return const {};
  }
}

/// The photo limit and its period a `429` [body] states, or null when it
/// states none.
PhotoLimitReached? _photoLimit(String body) {
  try {
    return switch (jsonDecode(body)) {
      {'photo_limit': final int limit, 'period': final String period}
          when limit >= 0 =>
        switch (_period(period)) {
          final period? => PhotoLimitReached(limit: limit, period: period),
          null => null,
        },
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// A `200`'s cards, and its `cursor` when it says the page was left unread
/// past them (`partial`).
Extracted _parseCards(String body, {required bool resumed}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const ServiceFailed('the success body is not JSON');
  }
  if (decoded case {'cards': final List<Object?> cards}
      when resumed || cards.isNotEmpty) {
    final cursor = switch (decoded) {
      {'partial': true, 'cursor': final String cursor} when cursor.isNotEmpty =>
        cursor,
      _ => null,
    };
    return (
      cards: [for (final card in cards) _parseCard(card)],
      cursor: cursor,
      setId: switch (decoded) {
        {'set_id': final String id} when id.isNotEmpty => id,
        _ => null,
      },
      unread: unreadPlaces(decoded['unread']),
      cut: decoded['partial'] == true && cursor == null,
    );
  }
  throw const ServiceFailed('the success body holds no card list');
}

/// A card of a non-empty `front` and `answer`, a `topic` of 1 to
/// [maxTopicChars] characters, a `kind` and the fields of its kind: a
/// vocabulary card's `senses`, each `{labels, meaning, examples}` as `deck`'s
/// [decodeSense] reads it (ADR 0075). A card with no `type`, or a `type` this
/// version does not know, is a concept, so a new type does not fail the
/// extraction. A cloze card's `cloze` and a table card's `table` become its
/// [wholeFront]. Other fields are not read.
CandidateCard _parseCard(Object? card) {
  if (card
      case final Map<String, Object?> fields &&
          {'front': final String front, 'answer': final String answer}
      when front.trim().isNotEmpty && answer.trim().isNotEmpty) {
    String? optional(String key) =>
        fields.containsKey(key) ? _text(fields[key]) : null;
    List<T> list<T>(String key, T Function(Object?) parse) =>
        switch (fields[key]) {
          null => const [],
          final List<Object?> items => [for (final item in items) parse(item)],
          _ => throw ServiceFailed('$key is not a list'),
        };
    final topic = _text(fields['topic']);
    if (topic.runes.length > maxTopicChars) {
      throw const ServiceFailed("a card's topic is too long");
    }
    final kind = switch (fields['kind']) {
      'note' => CardKind.note,
      'vocabulary' => CardKind.vocabulary,
      _ => throw const ServiceFailed('a card has no known kind'),
    };
    final type = switch (fields['type']) {
      final String name =>
        CardType.values.where((type) => type.name == name).firstOrNull ??
            CardType.concept,
      _ => CardType.concept,
    };
    final senses = list('senses', _parseSense);
    if (kind == CardKind.vocabulary && senses.isEmpty) {
      throw const ServiceFailed('a vocabulary card has no sense');
    }
    return CandidateCard(
      front: front.trim(),
      answer: answer.trim(),
      kind: kind,
      type: type,
      senses: kind == CardKind.vocabulary ? senses : const [],
      extras: list('extras', _parseExtra),
      pronunciation: optional('pronunciation'),
      examples: list('examples', _text),
      topic: topic,
      wholeFront: _wholeFront(type, front.trim(), fields),
    );
  }
  throw const ServiceFailed('a card has no front and answer');
}

/// A cloze card as a cloze block of [front], written as the server returns
/// it, Anki's `{{cN::answer}}` (its `cloze` field, `{answers}`, is only
/// checked to be there), or a table
/// card's `table`, `{columns, rows, blanks}`, under [front] as its name; null
/// for any other card. A cloze or table card without its field is refused.
/// The blocks' own decoding checks their shape (`deck.md`).
List<Content>? _wholeFront(
  CardType type,
  String front,
  Map<String, Object?> fields,
) {
  final block = switch ((type, fields)) {
    (CardType.cloze, {'cloze': Map<String, Object?>()}) => {
      'type': 'cloze',
      'v': 2,
      'payload': {'text': front},
    },
    (CardType.table, {'table': final Map<String, Object?> table}) => {
      'type': 'table',
      'payload': table,
    },
    (CardType.cloze || CardType.table, _) => throw ServiceFailed(
      'a ${type.name} card has no ${type.name}',
    ),
    _ => null,
  };
  if (block == null) return null;
  final List<Content> decoded;
  try {
    decoded = decodeContent(jsonEncode([block]));
  } on FormatException {
    throw ServiceFailed("a card's ${type.name} is not one");
  }
  if (type == CardType.cloze && decoded.single is! ClozeContent) {
    throw const ServiceFailed("a card's cloze front holds no blank");
  }
  return [if (type == CardType.table) TextContent(front), ...decoded];
}

CardSense _parseSense(Object? sense) => switch (decodeSense(sense)) {
  final decoded? => CardSense(
    labels: decoded.labels,
    meaning: decoded.meaning.trim(),
    examples: [for (final example in decoded.examples) example.trim()],
  ),
  null => throw const ServiceFailed(
    'a sense is not {labels, meaning, examples}',
  ),
};

Extra _parseExtra(Object? extra) => switch (extra) {
  {'label': final Object? label, 'text': final Object? text} => Extra(
    label: _text(label),
    text: _text(text),
  ),
  _ => throw const ServiceFailed('an extra is not a label and a text'),
};

String _text(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => throw const ServiceFailed('a card field is not non-empty text'),
};

/// The URL of `extract-cards` for the project whose PostgREST URL is
/// [restUrl]. The Supabase client builds both as `<project url>/rest/v1` and
/// `<project url>/functions/v1`, so the suffix is swapped. Throws
/// [ArgumentError] for a URL without that suffix.
Uri extractCardsUrl(String restUrl) {
  const rest = '/rest/v1';
  if (!restUrl.endsWith(rest)) {
    throw ArgumentError.value(restUrl, 'restUrl', 'does not end in $rest');
  }
  final project = restUrl.substring(0, restUrl.length - rest.length);
  return Uri.parse('$project/functions/v1/extract-cards');
}

/// The allowance `extraction_allowance()`'s [rows] hold: one row of a
/// `photo_limit`, null for no limit, its `period` and a `used`, neither number
/// below 0, and a `pick_photos` where the server gives one; null for anything
/// else.
ExtractionAllowance? parseAllowance(Object? rows) => switch (rows) {
  [
    {
          'photo_limit': final int? limit,
          'period': final String period,
          'used': final int used,
        } &&
        final row,
  ]
      when (limit == null || limit >= 0) && used >= 0 =>
    switch (_period(period)) {
      final period? => ExtractionAllowance(
        limit: limit,
        period: period,
        used: used,
        photosAtOnce: switch (row['pick_photos']) {
          final int photos when photos > 0 => photos,
          _ => ExtractionAllowance.defaultPhotosAtOnce,
        },
        pdf: switch (row) {
          {
            'pdf_open': true,
            'pick_pdf_pages': final int pages,
            'pdf_max_mb': final int megabytes,
          }
              when pages > 0 && megabytes > 0 =>
            (pagesAtOnce: pages, megabytes: megabytes),
          _ => null,
        },
      ),
      null => null,
    },
  _ => null,
};

/// The period the server names `month` or `day`; null for any other.
LimitPeriod? _period(String name) => switch (name) {
  'month' => LimitPeriod.month,
  'day' => LimitPeriod.day,
  _ => null,
};
