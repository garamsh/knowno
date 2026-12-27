import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/deck.dart';

/// The shared cases of supabase/fixtures/cover/[name], which
/// web/src/features/decks/__tests__/cover.test.ts reads too, so that a note
/// holds the same cover on the phone and the web.
Object? _read(String name) =>
    jsonDecode(File('../supabase/fixtures/cover/$name').readAsStringSync());

/// A name, the key of the cover its subject has, or null for none, and the
/// key of the cover the words choose.
typedef _Named = (String, String?, String?);

List<_Named> _names(String group) => [
  for (final row in (_read('names.json') as Map)[group] as List)
    if (row case [
      final String name,
      final String? subject,
      final String? cover,
    ])
      (name, subject, cover),
];

void main() {
  group('the cover a name says', () {
    final ours = _names('ours');
    final all = [...ours, ..._names('invented')];

    test('is another subject\'s for fewer than 2 names in 100, of the notes we publish and invented ones', () {
      expect(all.length, greaterThan(600));
      final wrong = [
        for (final (name, subject, _) in all)
          if (coverOfName(name) case final cover? when cover.key != subject)
            name,
      ];
      expect(wrong.length / all.length, lessThan(0.02));
      expect(
        {for (final (name, _, _) in all) name: coverOfName(name)?.key},
        {for (final (name, _, cover) in all) name: cover},
      );
    });

    test('is a different one for each of the ten notes we publish', () {
      final covers = [for (final (name, _, _) in ours) coverOfName(name)?.key];
      expect(covers, [for (final (_, subject, _) in ours) subject]);
      expect(covers.toSet(), hasLength(10));
    });
  });

  for (final row
      in (_read('choice.json') as List).cast<Map<String, Object?>>()) {
    test('the cover of a note: ${row['case']}', () {
      expect(
        coverOf(
          id: DeckId(row['id'] as String),
          name: row['name'] as String,
          icon: row['icon'] as String?,
          subject: row['subject'] as String?,
        ).key,
        row['cover'],
      );
    });
  }

  test('is the one stored under its key, over the name for the owner\'s and under it for the cards\'', () {
    Cover of(String name, String icon) => coverOf(
      id: const DeckId('00000000-0000-4000-8000-000000000001'),
      name: name,
      icon: icon,
    );
    expect(of('한국사', chosenCoverKey(Cover.snail)), Cover.snail);
    expect(of('한국사', autoCoverKey(Cover.teapot)), Cover.combPot);
    expect(of('3단원', autoCoverKey(Cover.teapot)), Cover.teapot);
  });

  for (final row
      in (_read('cards.json') as List).cast<Map<String, Object?>>()) {
    test('the cover of a note by its cards: ${row['name']}', () {
      expect(
        coverOfCards([
          for (final card
              in (row['cards'] as List).cast<Map<String, Object?>>())
            (front: card['front'] as String, back: card['back'] as String),
        ])?.key,
        row['cover'],
      );
    });
  }
}
