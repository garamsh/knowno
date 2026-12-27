import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knowno/database/database.dart';
import 'package:knowno/media/media.dart';
import 'package:knowno/media/src/sound_only.dart';
import 'package:uuid/uuid.dart';

import 'fakes.dart';
import 'taken_photo.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late FakeMediaServer server;
  late Directory directory;
  late MediaStore store;

  MediaStore storeOver(MediaServer server, Directory directory) => MediaStore(
    db,
    server,
    directory: directory,
    clock: () => DateTime.utc(2026, 10, 26),
    newId: const Uuid().v4,
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    server = FakeMediaServer();
    directory = newMediaDirectory();
    store = storeOver(server, directory);
  });

  tearDown(() async {
    await db.close();
    await deleteMediaDirectory(directory);
  });

  test(
    'an added image reads back at once from the device, before any upload',
    () async {
      server.offline = true;
      final image = preparedImage(1);
      final id = await store.addImage(image);

      expect(await store.read(id), image.bytes);
      expect(server.requests, 0, reason: 'the read is the device file');
      expect(File('${directory.path}/${id.value}').existsSync(), isTrue);
    },
  );

  test('a drain uploads each queued image with its row, then leaves the queue empty', () async {
    final image = preparedImage(1);
    final id = await store.addImage(image);

    expect(await store.drain(), isNull);
    expect(server.files[id], image.bytes);
    final row = server.rows[id]!;
    expect(
      (row.mimeType, row.byteSize, row.sha256),
      ('image/jpeg', image.bytes.length, image.sha256),
    );
    expect(await db.select(db.mediaUploads).get(), isEmpty);
  });

  test('clear leaves no file on the device, a sent one, one still queued and one whose download is under way alike', () async {
    final sent = await store.addImage(preparedImage(1));
    expect(await store.drain(), isNull);
    server.offline = true;
    await store.addImage(preparedImage(2));
    expect(directory.listSync(), hasLength(2));

    store.clear();
    expect(directory.existsSync(), isFalse);

    server.offline = false;
    final downloads = server.holdDownloads = Completer<void>();
    final requests = server.requests;
    final reading = store.read(sent);
    while (server.requests == requests) {
      await pumpEventQueue();
    }
    store.clear();
    downloads.complete();
    expect(await reading, isNotNull);
    expect(directory.existsSync(), isFalse);

    // Control: a read begun after it keeps its file, and an added one too.
    expect(await store.read(sent), isNotNull);
    await store.addImage(preparedImage(3));
    expect(directory.listSync(), hasLength(2));
  });

  test('a clear while a file is looked for or written keeps no file, where one before it does not touch it', () async {
    final sent = await store.addImage(preparedImage(1));
    expect(await store.drain(), isNull);
    server.shared[('owner', sent)] = storedSound();
    List<FileSystemEntity> kept() =>
        directory.existsSync() ? directory.listSync() : const [];
    store.clear();

    // The read waits for the device to say whether it holds the file.
    final reading = store.read(sent);
    store.clear();
    expect(await reading, isNotNull);
    expect(kept(), isEmpty);

    // The id is made last before the write, which then waits for the device.
    store = MediaStore(
      db,
      server,
      directory: directory,
      clock: () => DateTime.utc(2026, 10, 26),
      newId: () {
        scheduleMicrotask(() => store.clear());
        return const Uuid().v4();
      },
    );
    await store.addImage(preparedImage(2));
    expect(kept(), isEmpty);
    expect(await store.fetchShared('owner', [sent]), isEmpty);
    expect(kept(), isEmpty);

    // Control: with no clear under way each is kept.
    store = storeOver(server, directory);
    expect(await store.read(sent), isNotNull);
    await store.addImage(preparedImage(2));
    expect(await store.fetchShared('owner', [sent]), hasLength(1));
    expect(kept(), hasLength(3));
  });

  test('an added sound is uploaded as audio of its own type, and another device keeps the file it plays from after the first read (ADR 0112)', () async {
    final sound = preparedAudio(2500);
    final id = await store.addAudio(sound);
    expect(await store.drain(), isNull);
    final row = server.rows[id]!;
    expect(
      (row.kind.key, row.mimeType, row.byteSize, row.sha256),
      ('audio', 'audio/mp4', sound.bytes.length, sound.sha256),
    );

    final otherDirectory = newMediaDirectory();
    addTearDown(() => deleteMediaDirectory(otherDirectory));
    final other = storeOver(server, otherDirectory);
    final file = await other.fileOf(id);
    expect(await file!.readAsBytes(), sound.bytes);
    server.offline = true;
    final offline = await other.fileOf(id);
    expect(offline?.path, file.path, reason: 'played offline from the device');
    expect(await offline!.readAsBytes(), sound.bytes);
  });

  test('a sound longer than 60 seconds or larger than 5 MiB is refused, where one at both limits is prepared', () {
    final atLimit = prepareAudio(
      Uint8List(maxAudioBytes),
      mimeType: 'audio/mpeg',
      duration: maxAudioDuration,
    );
    expect(atLimit.duration, maxAudioDuration);

    expect(
      () => prepareAudio(
        Uint8List(maxAudioBytes + 1),
        mimeType: 'audio/mpeg',
        duration: const Duration(seconds: 1),
      ),
      throwsA(isA<MediaTooLarge>()),
    );
    expect(
      () => prepareAudio(
        Uint8List(10),
        mimeType: 'audio/mp4',
        duration: maxAudioDuration + const Duration(milliseconds: 1),
      ),
      throwsA(isA<MediaTooLarge>()),
    );
  });

  test('a drain that cannot reach the server keeps the image queued, and a later one uploads it', () async {
    final image = preparedImage(4);
    final id = await store.addImage(image);
    server.offline = true;

    expect(await store.drain(), isA<MediaTransferFailed>());
    expect(await db.select(db.mediaUploads).get(), hasLength(1));

    server.offline = false;
    expect(await store.drain(), isNull);
    expect(server.files[id], image.bytes);
  });

  test('a refused image stays queued and is not sent again until asked, while the others are uploaded', () async {
    final large = await store.addImage(preparedWholeImage(400, 400));
    final small = await store.addImage(preparedImage(1));
    server.maxFileBytes = 1000;

    expect(await store.drain(), isA<MediaRefused>());
    expect(server.files.keys, [small]);

    final requests = server.requests;
    expect(await store.drain(), isA<MediaRefused>());
    expect(server.requests, requests, reason: 'nothing is sent again');

    server.maxFileBytes = null;
    store.retryRefused();
    expect(await store.drain(), isNull);
    expect(server.files.keys, containsAll([small, large]));
  });

  test('a released image is never uploaded, and a drain deletes it from the server and the device', () async {
    final stored = await store.addImage(preparedImage(1));
    await store.drain();
    final unsent = await store.addImage(preparedImage(2));

    await store.release(stored);
    await store.release(unsent);
    expect(await store.drain(), isNull);

    expect(server.files, isEmpty);
    expect(server.rows, isEmpty);
    expect(File('${directory.path}/${stored.value}').existsSync(), isFalse);
    expect(File('${directory.path}/${unsent.value}').existsSync(), isFalse);
    expect(await db.select(db.mediaDeletions).get(), isEmpty);
  });

  test(
    'a deletion the server does not answer stays queued until it does',
    () async {
      final id = await store.addImage(preparedImage(1));
      await store.drain();
      await store.release(id);
      server.offline = true;

      expect(await store.drain(), isA<MediaTransferFailed>());
      expect(await db.select(db.mediaDeletions).get(), hasLength(1));

      server.offline = false;
      expect(await store.drain(), isNull);
      expect(server.files, isEmpty);
    },
  );

  test(
    'an image another device stored is downloaded once and kept on this device',
    () async {
      final otherDirectory = newMediaDirectory();
      addTearDown(() => deleteMediaDirectory(otherDirectory));
      final image = preparedImage(7);
      final id = await store.addImage(image);
      await store.drain();
      final other = storeOver(server, otherDirectory);

      expect(await other.read(id), image.bytes);
      server.offline = true;
      expect(await other.read(id), image.bytes, reason: 'kept on the device');
    },
  );

  test('an image neither the device nor a reachable server holds reads as null, and a later read tries again', () async {
    const id = MediaId('00000000-0000-4000-8000-0000000000aa');
    server.offline = true;
    expect(await store.read(id), isNull);

    server.offline = false;
    expect(await store.read(id), isNull, reason: 'the server holds none');
    final image = preparedImage(9);
    server.files[id] = image.bytes;
    expect(await store.read(id), image.bytes);
  });

  group("another user's files (ADR 0113)", () {
    const owner = '00000000-0000-4000-8000-00000000000b';
    const photo = MediaId('00000000-0000-4000-8000-0000000000b1');
    const recording = MediaId('00000000-0000-4000-8000-0000000000b2');
    const picked = MediaId('00000000-0000-4000-8000-0000000000b3');
    const unknown = MediaId('00000000-0000-4000-8000-0000000000b4');
    const adts = MediaId('00000000-0000-4000-8000-0000000000b5');
    const untagged = MediaId('00000000-0000-4000-8000-0000000000b6');
    const png = MediaId('00000000-0000-4000-8000-0000000000b7');
    const webp = MediaId('00000000-0000-4000-8000-0000000000b8');
    const wave = MediaId('00000000-0000-4000-8000-0000000000b9');
    final image = preparedImage(3);

    setUp(() {
      server.shared[(owner, photo)] = image.bytes;
      server.shared[(owner, recording)] = soundFixture('moov-last.m4a');
      server.shared[(owner, picked)] = soundFixture('tagged.mp3');
      server.shared[(owner, unknown)] = Uint8List.fromList([1, 2, 3, 4]);
      server.shared[(owner, adts)] = soundOnly(soundFixture('tagged.aac'));
      server.shared[(owner, untagged)] = soundOnly(soundFixture('tagged.mp3'));
      server.shared[(owner, png)] = img.encodePng(takenPhoto());
      server.shared[(owner, webp)] = img.encodeWebP(takenPhoto());
      // A RIFF file of another form, which the bucket does not take.
      server.shared[(owner, wave)] = Uint8List.fromList(
        'RIFF\x04\x00\x00\x00WAVE'.codeUnits,
      );
    });

    List<String> filesOnDevice() => [
      if (directory.existsSync())
        for (final file in directory.listSync()) file.uri.pathSegments.last,
    ];

    test('a PNG or a WebP photo an MCP card stored is kept in a copy, a RIFF file of another form left out', () async {
      final fetched = await store.fetchShared(owner, [png, webp, wave]);

      expect(
        {
          for (final MapEntry(:key, :value) in fetched.entries)
            key: (value.kind.key, value.mimeType),
        },
        {png: ('image', 'image/png'), webp: ('image', 'image/webp')},
      );
    });

    test('are read from their owner\'s folder with the kind and type their bytes show, an ADTS stream as audio/mp4 apart from an MP3 frame', () async {
      final fetched = await store.fetchShared(owner, [
        photo,
        recording,
        picked,
        unknown,
        adts,
        untagged,
      ]);

      expect(
        {
          for (final MapEntry(:key, :value) in fetched.entries)
            key: (value.kind.key, value.mimeType),
        },
        {
          photo: ('image', 'image/jpeg'),
          recording: ('audio', 'audio/mp4'),
          picked: ('audio', 'audio/mpeg'),
          adts: ('audio', 'audio/mp4'),
          untagged: ('audio', 'audio/mpeg'),
        },
        reason: 'bytes of no type the bucket takes are left out',
      );
    });

    test(
      'a copied picture is stored and uploaded as its pixels alone',
      () async {
        server.shared[(owner, photo)] = img.encodeJpg(takenPhoto());
        const pictures = [photo, png, webp];
        for (final id in pictures) {
          expectTaken(server.shared[(owner, id)]!);
        }

        final fetched = await store.fetchShared(owner, pictures);
        for (final file in fetched.values) {
          await store.addFetched(file);
        }
        expect(await store.drain(), isNull);

        expect(fetched.keys, unorderedEquals(pictures));
        for (final MapEntry(key: id, value: file) in fetched.entries) {
          final uploaded = server.files[file.id]!;
          expectPixelsOnly(uploaded);
          expect(await store.read(file.id), uploaded);
          final row = server.rows[file.id]!;
          expect(
            (row.byteSize, row.sha256),
            (uploaded.length, sha256.convert(uploaded).toString()),
          );
          expect(
            img.decodeImage(uploaded)!.getBytes(),
            img.decodeImage(server.shared[(owner, id)]!)!.getBytes(),
          );
        }
      },
    );

    test('a copied sound is stored and uploaded as its sound alone, and one cut short is left out', () async {
      final whole = soundFixture('moov-last.m4a');
      server.shared[(owner, untagged)] = Uint8List.sublistView(
        whole,
        0,
        whole.length - 1,
      );

      final fetched = await store.fetchShared(owner, [
        recording,
        picked,
        untagged,
      ]);
      for (final file in fetched.values) {
        await store.addFetched(file);
      }
      expect(await store.drain(), isNull);

      expect(fetched.keys, unorderedEquals([recording, picked]));
      for (final MapEntry(key: id, value: file) in fetched.entries) {
        final uploaded = server.files[file.id]!;
        expect(uploaded, soundOnly(server.shared[(owner, id)]!));
        final row = server.rows[file.id]!;
        expect(
          (row.byteSize, row.sha256),
          (uploaded.length, sha256.convert(uploaded).toString()),
        );
      }
    });

    test('a fetched file is kept on the device under a new id, unqueued, until it is queued for upload or discarded', () async {
      final fetched = await store.fetchShared(owner, [photo, recording]);
      final ownPhoto = fetched[photo]!;
      final ownRecording = fetched[recording]!;

      expect(ownPhoto.id, isNot(photo));
      expect(
        filesOnDevice(),
        unorderedEquals([ownPhoto.id.value, ownRecording.id.value]),
      );
      expect(await db.select(db.mediaUploads).get(), isEmpty);
      // Control: the owner's id names no file of the user's own.
      expect(await store.read(photo), isNull);

      expect(await store.addFetched(ownPhoto), ownPhoto.id);
      await store.discardFetched([ownRecording]);

      expect(filesOnDevice(), [ownPhoto.id.value]);
      expect(await store.read(ownPhoto.id), image.bytes);
      expect(await store.drain(), isNull);
      expect(
        (server.rows[ownPhoto.id]!.kind.key, server.rows[ownPhoto.id]!.sha256),
        ('image', image.sha256),
      );
      expect(server.files[ownPhoto.id], image.bytes);
      expect(server.files.keys, [
        ownPhoto.id,
      ], reason: 'a discarded file is never uploaded');
    });

    test('a file the network fails to bring twice is read on the third try, and one it fails three times is left out', () async {
      server.failingDownloads[photo] = 2;
      server.failingDownloads[recording] = 3;

      final fetched = await store.fetchShared(owner, [photo, recording]);

      expect(fetched.keys, [photo]);
      expect(server.failingDownloads, {photo: 0, recording: 0});
      expect(server.requests, 6);
    });

    test('a file the owner removed is left out without a retry', () async {
      server.shared.remove((owner, photo));

      final fetched = await store.fetchShared(owner, [photo, recording]);

      expect(fetched.keys, [recording]);
      expect(server.requests, 2);
    });
  });
}
