import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// What a camera or an editor writes beside the pixels of [takenPhoto], in
/// the text a file holds it in.
const _writtenBeside = ['Exif', 'EXIF', 'eXIf', 'Halcyon', '2026:10'];

/// The colours of the corners of [takenPhoto] as it is drawn: top left, top
/// right, bottom left and bottom right.
const _corners = [(220, 30, 30), (30, 200, 30), (30, 30, 220), (240, 240, 240)];

/// A photo drawn 64 px wide and 32 px high, a colour in each quarter, stored
/// as [orientation] turns it, with a colour profile and what a camera writes
/// beside the pixels.
img.Image takenPhoto({int orientation = 1, int scale = 1}) {
  final (width, height) = (64 * scale, 32 * scale);
  final turned = orientation >= 5;
  final stored = img.Image(
    width: turned ? height : width,
    height: turned ? width : height,
  );
  final (right, bottom) = (width - 1, height - 1);
  for (final pixel in stored) {
    // Where the Exif specification draws the stored pixel.
    final (x, y) = switch (orientation) {
      2 => (right - pixel.x, pixel.y),
      3 => (right - pixel.x, bottom - pixel.y),
      4 => (pixel.x, bottom - pixel.y),
      5 => (pixel.y, pixel.x),
      6 => (right - pixel.y, pixel.x),
      7 => (right - pixel.y, bottom - pixel.x),
      8 => (pixel.y, bottom - pixel.x),
      _ => (pixel.x, pixel.y),
    };
    final (r, g, b) = _corners[(y * 2 ~/ height) * 2 + (x * 2 ~/ width)];
    pixel.setRgb(r, g, b);
  }
  stored
    ..iccProfile = img.IccProfile(
      'P3',
      img.IccProfileCompression.none,
      ascii.encode('a colour profile'),
    )
    ..textData = {'Comment': 'Halcyon'};
  stored.exif.imageIfd
    ..orientation = orientation
    ..make = 'Halcyon';
  stored.exif.exifIfd['DateTimeOriginal'] = '2026:10:02 09:30:00';
  stored.exif.gpsIfd
    ..gpsLatitudeRef = 'N'
    ..gpsLatitude = 12.5;
  return stored;
}

/// Expects [taken] to hold what [takenPhoto] writes beside the pixels.
void expectTaken(Uint8List taken) {
  expect(holdsText(taken, 'Halcyon'), isTrue);
  // The decoder reads no Exif from a PNG.
  if (img.findFormatForData(taken) == img.ImageFormat.png) return;
  expect(img.decodeImage(taken)!.exif.gpsIfd.gpsLatitude, 12.5);
}

/// Whether [bytes] holds [text].
bool holdsText(Uint8List bytes, String text) =>
    latin1.decode(bytes).contains(text);

/// Expects [bytes] to hold nothing a camera wrote beside the pixels but, in a
/// file of an [orientation], that alone.
void expectPixelsOnly(Uint8List bytes, {int orientation = 1}) {
  for (final text in _writtenBeside) {
    if (orientation != 1 && text.toLowerCase() == 'exif') continue;
    expect(holdsText(bytes, text), isFalse, reason: text);
  }
  expect(img.decodeImage(bytes)!.exif.gpsIfd.isEmpty, isTrue);
}

/// Expects [image] to show each corner of [takenPhoto] where it is drawn.
void expectUpright(img.Image image, {String? reason}) {
  for (final (index, (r, g, b)) in _corners.indexed) {
    final pixel = image.getPixel(
      image.width * (index.isEven ? 1 : 3) ~/ 4,
      image.height * (index < 2 ? 1 : 3) ~/ 4,
    );
    expect(
      [pixel.r, pixel.g, pixel.b],
      [closeTo(r, 24), closeTo(g, 24), closeTo(b, 24)],
      reason: '$reason, corner $index',
    );
  }
}
