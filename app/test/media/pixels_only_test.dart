import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knowno/media/media.dart';
import 'package:knowno/media/src/pixels_only.dart';

import 'taken_photo.dart';

/// [png] with a chunk holding [exif] before its pixels, as a phone's own PNG
/// has. The chunk's checksum is left at 0, which no reader of it checks.
Uint8List _pngWithExif(Uint8List png, img.ExifData exif) {
  final tiff = img.OutputBuffer();
  exif.write(tiff);
  final body = tiff.getBytes();
  const afterHeader = 8 + 25;
  return Uint8List.fromList([
    ...png.take(afterHeader),
    ...(ByteData(4)..setUint32(0, body.length)).buffer.asUint8List(),
    ...'eXIf'.codeUnits,
    ...body,
    0, 0, 0, 0, //
    ...png.skip(afterHeader),
  ]);
}

void main() {
  final encoders = <String, Uint8List Function(img.Image)>{
    'JPEG': img.encodeJpg,
    'PNG': (image) => _pngWithExif(img.encodePng(image), image.exif),
    'WebP': img.encodeWebP,
    'lossy WebP': (image) => img.encodeWebP(image, lossless: false),
  };

  for (final MapEntry(key: type, value: encode) in encoders.entries) {
    test(
      'a $type keeps its pixels and its colour profile and loses the rest',
      () {
        final taken = encode(takenPhoto());
        expectTaken(taken);

        final kept = pixelsOnly(taken);

        expectPixelsOnly(kept);
        final (before, after) = (
          img.decodeImage(taken)!,
          img.decodeImage(kept)!,
        );
        expect(after.getBytes(), before.getBytes());
        expect(
          after.iccProfile?.decompressed(),
          before.iccProfile!.decompressed(),
        );
        expect(pixelsOnly(kept), kept, reason: 'nothing more to leave out');
      },
    );
  }

  test('the shared pictures are kept as the server functions keep them', () {
    // supabase/functions/_shared/pixels_test.ts reads them too.
    Uint8List picture(String name) =>
        File('../supabase/fixtures/picture/$name').readAsBytesSync();
    final file = jsonDecode(
      utf8.decode(picture('pictures.json')),
    ) as Map<String, Object?>;

    for (final MapEntry(key: name, value: digest)
        in (file['stored']! as Map<String, Object?>).entries) {
      final kept = pixelsOnly(picture(name));

      expect(sha256.convert(kept).toString(), digest, reason: name);
      // Their colours are Display P3 values, which the decoder does not
      // convert, so each is compared with its own source.
      final decoded = img.decodeImage(kept)!;
      // The decoder refuses the reserved segments of preview.jpg, which has
      // the pixels of upright.jpg.
      final source = img.decodeImage(
        picture(name == 'preview.jpg' ? 'upright.jpg' : name),
      )!;
      expect(decoded.getBytes(), source.getBytes(), reason: name);
      // The decoder reads no orientation from a PNG.
      if (name.endsWith('.png')) continue;
      final upright = img.bakeOrientation(decoded);
      expect((upright.width, upright.height), (64, 32), reason: name);
    }
  });

  test('a file of a great many small parts keeps those listed, in their '
      'order', () {
    const count = 200000;
    Uint8List times(List<int> part) =>
        Uint8List.fromList([for (var i = 0; i < count; i++) ...part]);
    Uint8List file(
      List<int> start,
      Uint8List parts, [
      List<int> end = const [],
    ]) => Uint8List.fromList([...start, ...parts, ...end]);

    const restart = [0xFF, 0xDD, 0, 2];
    const comment = [0xFF, 0xFE, 0, 2];
    expect(
      pixelsOnly(
        file(
          const [0xFF, 0xD8],
          times([...restart, ...comment]),
          const [0xFF, 0xD9],
        ),
      ),
      file(const [0xFF, 0xD8], times(restart), const [0xFF, 0xD9]),
    );

    List<int> chunk(String type) => [0, 0, 0, 0, ...type.codeUnits, 0, 0, 0, 0];
    final png = '\x89PNG\r\n\x1a\n'.codeUnits;
    expect(
      pixelsOnly(file(png, times([...chunk('IDAT'), ...chunk('tEXt')]))),
      file(png, times(chunk('IDAT'))),
    );

    List<int> part(String type) => [...type.codeUnits, 0, 0, 0, 0];
    Uint8List webP(Uint8List parts) {
      final whole = file('RIFF\x00\x00\x00\x00WEBP'.codeUnits, parts);
      ByteData.sublistView(whole).setUint32(4, whole.length - 8, Endian.little);
      return whole;
    }

    expect(
      pixelsOnly(webP(times([...part('ALPH'), ...part('XMP ')]))),
      webP(times(part('ALPH'))),
    );

    // Exif that ends inside its first entry.
    final exif =
        'MM\x00*\x00\x00\x00\x08\x00\x01\x01\x12\x00\x03\x00\x00'.codeUnits;
    expect(
      pixelsOnly(
        file(
          const [0xFF, 0xD8],
          times([
            ...restart,
            ...[0xFF, 0xE1, 0, 8 + exif.length],
            ...'Exif\x00\x00'.codeUnits,
            ...exif,
          ]),
          const [0xFF, 0xD9],
        ),
      ),
      file(const [0xFF, 0xD8], times(restart), const [0xFF, 0xD9]),
    );
    expect(
      pixelsOnly(
        file(
          png,
          times([
            ...chunk('IDAT'),
            ...[0, 0, 0, exif.length],
            ...'eXIf'.codeUnits,
            ...exif,
            ...[0, 0, 0, 0],
          ]),
        ),
      ),
      file(png, times(chunk('IDAT'))),
    );
    // A WebP names its Exif in the header it opens with.
    final header = [...'VP8X'.codeUnits, 10, 0, 0, 0, ...Uint8List(10)];
    expect(
      pixelsOnly(
        webP(
          file(
            header,
            times([
              ...part('ALPH'),
              ...'EXIF'.codeUnits,
              ...[exif.length, 0, 0, 0],
              ...exif,
            ]),
          ),
        ),
      ),
      webP(file(header, times(part('ALPH')))),
    );
  });

  test('a JPEG and a WebP name their orientation and nothing else', () {
    for (final encode in [encoders['JPEG']!, encoders['WebP']!]) {
      for (var orientation = 2; orientation <= 8; orientation++) {
        final kept = pixelsOnly(encode(takenPhoto(orientation: orientation)));

        expectPixelsOnly(kept, orientation: orientation);
        final upright = img.bakeOrientation(img.decodeImage(kept)!);
        expect((upright.width, upright.height), (64, 32));
        expectUpright(upright, reason: 'orientation $orientation');
      }
    }
  });

  test('a PNG names its orientation and nothing else', () {
    final kept = pixelsOnly(encoders['PNG']!(takenPhoto(orientation: 6)));

    expectPixelsOnly(kept, orientation: 6);
    final at = String.fromCharCodes(kept).indexOf('eXIf');
    expect(
      img.ExifData.fromInputBuffer(
        img.InputBuffer(Uint8List.sublistView(kept, at + 4)),
      ).imageIfd.orientation,
      6,
    );
  });

  test('what follows the end of a JPEG, and its comments, are left out', () {
    final jpeg = pixelsOnly(img.encodeJpg(takenPhoto()));
    const comment = [0xFF, 0xFE, 0, 8, 0x41, 0x75, 0x72, 0x6F, 0x72, 0x61];

    final kept = pixelsOnly(
      Uint8List.fromList([
        ...jpeg.take(2),
        ...comment,
        ...jpeg.skip(2),
        ...'Aurora'.codeUnits,
      ]),
    );

    expect(kept, jpeg);
  });

  test(
    'a file cut off inside a part is unreadable, where the whole is not',
    () {
      for (final encode in [encoders['PNG']!, encoders['WebP']!]) {
        final whole = encode(takenPhoto());
        expect(pixelsOnly(whole), isNotEmpty);
        expect(
          () => pixelsOnly(Uint8List.sublistView(whole, 0, whole.length ~/ 2)),
          throwsA(isA<MediaUnreadable>()),
        );
      }
      final jpeg = img.encodeJpg(takenPhoto());
      expect(
        () => pixelsOnly(Uint8List.sublistView(jpeg, 0, 40)),
        throwsA(isA<MediaUnreadable>()),
      );
    },
  );

  test('a WebP frame whose part runs past it is unreadable, where one that '
      'fits is not', () {
    List<int> part(String type, int size, int body) => [
      ...type.codeUnits,
      ...[size, 0, 0, 0],
      ...Uint8List(body),
    ];
    Uint8List frame(List<int> inside) {
      final file = Uint8List.fromList([
        ...'RIFF\x00\x00\x00\x00WEBPANMF'.codeUnits,
        ...[inside.length, 0, 0, 0],
        ...inside,
        ...part('ALPH', 0, 0),
      ]);
      ByteData.sublistView(file).setUint32(4, file.length - 8, Endian.little);
      return file;
    }

    final fields = Uint8List(16);
    final whole = frame([...fields, ...part('VP8L', 2, 2)]);
    expect(pixelsOnly(whole), whole);
    for (final inside in [
      [...fields, ...part('VP8L', 4, 2)],
      [...fields, ...'VP8L'.codeUnits],
      Uint8List(14),
    ]) {
      expect(() => pixelsOnly(frame(inside)), throwsA(isA<MediaUnreadable>()));
    }
  });
}
