import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/media/media.dart';
import 'package:knowno/media/src/audio.dart';
import 'package:knowno/media/src/sound_only.dart';

import 'fakes.dart';
import 'taken_photo.dart';

// The sounds of supabase/fixtures/sound/, which
// web/src/features/decks/__tests__/sound-only.test.ts reads too, so the phone
// and the web store the same bytes.

void main() {
  final digests =
      (jsonDecode(utf8.decode(soundFixture('sounds.json')))
              as Map<String, Object?>)['stored']!
          as Map<String, Object?>;

  for (final MapEntry(key: name, value: digest) in digests.entries) {
    test('$name keeps its sound and loses the rest', () {
      final file = soundFixture(name);
      expect(holdsText(file, 'Halcyon'), isTrue, reason: 'the setup');

      final stored = soundOnly(file);

      expect(holdsText(stored, 'Halcyon'), isFalse);
      expect(sha256.convert(stored).toString(), digest);
      expect(soundOnly(stored), stored, reason: 'nothing more to leave out');
    });
  }

  test(
    'an MPEG-4 file cut short anywhere is unreadable, where the whole is not',
    () {
      for (final name in ['moov-first.m4a', 'moov-last.m4a']) {
        final file = soundFixture(name);
        expect(soundOnly(file), hasLength(file.length));
        for (var length = 0; length < file.length; length++) {
          expect(
            () => soundOnly(Uint8List.sublistView(file, 0, length)),
            throwsA(isA<MediaUnreadable>()),
            reason: '$name at $length',
          );
        }
      }
    },
  );

  test('an MPEG-4 file whose sound is not where it says is unreadable', () {
    final file = soundFixture('moov-last.m4a');
    final offsets = latin1.decode(file).indexOf('stco') + 12;
    file.buffer.asByteData().setUint32(offsets, file.length);

    expect(() => soundOnly(file), throwsA(isA<MediaUnreadable>()));
  });

  test('an MPEG-4 file whose sound is encrypted is unreadable', () {
    final file = soundFixture('entry.m4a');
    file.setAll(latin1.decode(file).indexOf('pinf'), latin1.encode('sinf'));

    expect(() => soundOnly(file), throwsA(isA<MediaUnreadable>()));
  });

  test('an MP3 file loses a last frame cut short and keeps the others', () {
    final stored = soundOnly(soundFixture('tagged.mp3'));

    final cut = soundOnly(Uint8List.sublistView(stored, 0, stored.length - 1));

    expect(cut.length, inExclusiveRange(0, stored.length - 1));
    expect(cut, stored.sublist(0, cut.length));
  });

  test('a file without a sound is unreadable', () {
    for (final bytes in [
      Uint8List(0),
      Uint8List(4096),
      preparedImage(1).bytes,
    ]) {
      expect(() => soundOnly(bytes), throwsA(isA<MediaUnreadable>()));
    }
  });

  test(
    'a picked file is stored as its sound alone, by its own length and digest',
    () async {
      final file = soundFixture('tagged.mp3');
      late Uint8List played;

      final prepared = await preparePickedAudio(
        file,
        mimeType: 'audio/mpeg',
        lengthOf: (sound) async {
          played = sound;
          return const Duration(milliseconds: 400);
        },
      );

      expect(prepared.bytes, soundOnly(file));
      expect(played, prepared.bytes, reason: 'the player reads what is stored');
      expect(prepared.sha256, digests['tagged.mp3']);
      expect(prepared.duration, const Duration(milliseconds: 400));
    },
  );
}
