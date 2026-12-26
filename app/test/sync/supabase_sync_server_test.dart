import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/sync/sync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _t0 = DateTime.utc(2026, 10, 15, 9);

DeckRow _deck(String id, String visibility) => DeckRow(
  id: id,
  name: id,
  visibility: visibility,
  publication: visibility,
  publishedAt: visibility == 'public' ? _t0 : null,
  description: visibility == 'public' ? 'about' : null,
  createdAt: _t0,
  updatedAt: _t0,
  dirty: true,
);

void main() {
  test('a deck row that says public is pushed without a visibility or a '
      'publication time, a private one with both', () async {
    final sent = <List<Map<String, dynamic>>>[];
    final client = SupabaseClient(
      'https://example.test',
      'anon-key',
      httpClient: MockClient((request) async {
        sent.add([
          for (final row in jsonDecode(request.body) as List<dynamic>)
            row as Map<String, dynamic>,
        ]);
        return http.Response('', 201, request: request);
      }),
    );
    addTearDown(client.dispose);

    await SupabaseSyncServer(client).pushDecks(const UserId('owner'), [
      _deck('shared', 'public'),
      _deck('mine', 'private'),
      _deck('also-shared', 'public'),
    ]);

    // Two requests, since a bulk upsert takes one set of keys.
    expect(sent, hasLength(2));
    final (privates, publics) = sent.first.first['id'] == 'mine'
        ? (sent.first, sent.last)
        : (sent.last, sent.first);
    expect([for (final row in privates) row['id']], ['mine']);
    expect(privates.single, containsPair('visibility', 'private'));
    expect(privates.single, containsPair('published_at', null));
    expect([for (final row in publics) row['id']], ['shared', 'also-shared']);
    for (final row in publics) {
      expect(row.keys, isNot(contains('visibility')));
      expect(row.keys, isNot(contains('published_at')));
      // The rest of the row still reaches the server.
      expect(row, containsPair('description', 'about'));
      expect(row, containsPair('user_id', 'owner'));
    }
  });

  test('a pulled deck keeps the publication the server holds, so a held '
      'deck is not read as public', () async {
    Map<String, Object?> row(
      String id,
      String visibility,
      String publication,
    ) => {
      'id': id,
      'name': id,
      'visibility': visibility,
      'publication': publication,
      'published_at': visibility == 'public'
          ? '2026-10-15T09:00:00.000Z'
          : null,
      'description': null,
      'icon': null,
      'color': null,
      'image_media_id': null,
      'created_at': '2026-10-15T09:00:00.000Z',
      'updated_at': '2026-10-15T09:00:00.000Z',
      'deleted_at': null,
      'revision': 1,
    };
    final client = SupabaseClient(
      'https://example.test',
      'anon-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode([
            row('checked', 'public', 'checking'),
            row('held', 'public', 'held'),
            row('refused', 'private', 'refused'),
            row('open', 'public', 'public'),
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    addTearDown(client.dispose);

    final pulled = await SupabaseSyncServer(client)
        .pullDecks(const UserId('owner'), 0, 100);

    expect(
      {for (final deck in pulled) deck.row.id: deck.row.publication},
      {
        'checked': 'checking',
        'held': 'held',
        'refused': 'refused',
        'open': 'public',
      },
    );
  });

  group('a push the server answers with', () {
    Future<Object?> failureOf(int status, String body) async {
      final client = SupabaseClient(
        'https://example.test',
        'anon-key',
        httpClient: MockClient(
          (request) async => http.Response(body, status, request: request),
        ),
      );
      addTearDown(client.dispose);
      try {
        await SupabaseSyncServer(client)
            .pushDecks(const UserId('owner'), [_deck('mine', 'private')]);
        return null;
      } on SyncFailure catch (failure) {
        return failure;
      }
    }

    String error(String code) => '{"code":"$code","message":"no"}';

    for (final (status, body, refusal) in [
      (413, '<html>Request Entity Too Large</html>', Refusal.tooLarge),
      (413, '{"message":"Request size limit exceeded"}', Refusal.tooLarge),
      (413, '', Refusal.tooLarge),
      (500, error('54000'), Refusal.tooLarge),
      (409, error('23503'), Refusal.missingParent),
      (400, error('23514'), Refusal.row),
      (400, error('22P05'), Refusal.row),
      (403, error('42501'), Refusal.row),
      (403, '<html>blocked</html>', Refusal.row),
      (422, '', Refusal.row),
    ]) {
      test('$status $body is refused for $refusal', () async {
        expect(
          await failureOf(status, body),
          isA<SyncRefused>().having((it) => it.refusal, 'refusal', refusal),
        );
      });
    }

    for (final (status, body) in [
      (401, error('PGRST301')),
      (401, ''),
      (429, ''),
      (500, error('57014')),
      (502, '<html>bad gateway</html>'),
      (503, error('53300')),
      (504, ''),
      (400, error('PGRST204')),
    ]) {
      test('$status $body fails the run, refusing no row', () async {
        final failure = await failureOf(status, body);
        expect(failure, isA<SyncFailure>());
        expect(failure, isNot(isA<SyncRefused>()));
      });
    }
  });
}
