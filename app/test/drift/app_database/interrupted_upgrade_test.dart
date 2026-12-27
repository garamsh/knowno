import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/database/database.dart';

import 'generated/schema.dart';

const _at = '2026-10-02T09:30:00.000Z';
const _due = '2026-10-05T09:30:00.000Z';

/// A deck, two cards, their answers and states, the owner and the settings, some
/// not yet pushed, in columns that schemas 14 and 15 share.
final _rows = [
  "INSERT INTO decks (id, name, visibility, created_at, updated_at, dirty) "
      "VALUES ('deck', 'French', 'public', '$_at', '$_at', 0)",
  for (final (card, dirty) in [('un', 0), ('deux', 1)]) ...[
    "INSERT INTO cards (id, deck_id, front, back, card_key, source, template, "
        "template_version, created_at, updated_at, dirty) VALUES ('$card', "
        "'deck', '[]', '[]', '$card', 'manual', 'free', 2, '$_at', '$_at', $dirty)",
    "INSERT INTO reviews (id, card_id, rating, reviewed_at, duration_ms, "
        "fuzz_factor, updated_at, dirty) "
        "VALUES ('review $card', '$card', 'good', '$_at', 1200, 0.5, '$_at', $dirty)",
    "INSERT INTO card_states (card_id, stability, difficulty, last_review, due, "
        "updated_at, dirty) "
        "VALUES ('$card', 2.3065, 2.118, '$_at', '$_due', '$_at', $dirty)",
  ],
  "INSERT INTO sync_state (id, owner, decks_revision, cards_revision, "
      "reviews_revision, card_states_revision) VALUES (0, 'ada', 1, 2, 3, 4)",
  "INSERT INTO study_settings (id, daily_minutes, updated_at, dirty) "
      "VALUES (0, 25, '$_at', 1)",
];

/// What [file] holds: its version, its schema and every row.
Future<Map<String, Object?>> _read(File file) async {
  final db = AppDatabase(NativeDatabase(file));
  try {
    Future<List<Map<String, Object?>>> select(String sql) async => [
      for (final row in await db.customSelect(sql).get()) row.data,
    ];
    final schema = await select(
      'SELECT type, name, sql FROM sqlite_master ORDER BY name',
    );
    return {
      'version': await select('PRAGMA user_version'),
      'schema': schema,
      'foreign keys broken': await select('PRAGMA foreign_key_check'),
      for (final entry in schema)
        if (entry['type'] == 'table')
          '${entry['name']}': await select('SELECT * FROM "${entry['name']}"'),
    };
  } finally {
    await db.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory files;
  setUp(() => files = Directory.systemTemp.createTempSync('upgrade'));
  tearDown(() => files.deleteSync(recursive: true));

  /// A device's database at [version], holding [_rows].
  Future<File> old(int version) async {
    final schema = await SchemaVerifier(GeneratedHelper()).schemaAt(version);
    for (final row in _rows) {
      schema.rawDatabase.execute(row);
    }
    final file = File('${files.path}/$version.sqlite');
    schema.rawDatabase.execute('VACUUM INTO ?', [file.path]);
    schema.close();
    return file;
  }

  // 14 is the schema of v1.0.1 to v1.0.3, 15 that of v1.1.0 to v1.1.3-rc.2.
  for (final version in [14, 15]) {
    test('an app ended at any commit of the upgrade from $version opens again '
        'with every row', () async {
      final before = await old(version);
      File copy(String name) => before.copySync('${files.path}/$name.sqlite');

      /// Upgrades [file] in an app that ends at commit [last], which is not
      /// taken; returns how many commits it came to.
      Future<int> upgrade(File file, {int? last}) async {
        var commits = 0;
        final db = AppDatabase(
          NativeDatabase(
            file,
            setup: (raw) => raw.commitFilter = () {
              commits++;
              return last == null || commits < last;
            },
          ),
        );
        try {
          await db.customSelect('SELECT 1').get();
        } on Object {
          if (last == null) rethrow;
        }
        await db.close();
        return commits;
      }

      final whole = copy('whole');
      final commits = await upgrade(whole);
      final expected = await _read(whole);
      expect(expected['version'], [
        {'user_version': GeneratedHelper.versions.last},
      ]);
      expect(expected['foreign keys broken'], isEmpty);
      expect(expected['cards'], hasLength(2));
      expect(expected['reviews'], hasLength(2));
      expect(expected['card_memories'], hasLength(2));
      expect(commits, greaterThan(0));

      for (var last = 1; last <= commits; last++) {
        final file = copy('$last');
        expect(await upgrade(file, last: last), greaterThanOrEqualTo(last));
        expect(await _read(file), expected, reason: 'ended at commit $last');
      }
    });
  }
}
