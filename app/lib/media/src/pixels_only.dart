import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:image/image.dart' as img;

import 'failure.dart';
import 'model.dart';

/// [encoded], a JPEG, PNG or WebP image, holding only its pixels, how they are
/// drawn and which way up: every part of the file not known to be one of those
/// is left out, and the compressed pixels are copied as they are. Bytes of
/// another type are returned unchanged. Throws [MediaUnreadable] for a file
/// whose parts cannot be told apart.
Uint8List pixelsOnly(Uint8List encoded) {
  try {
    return switch (mediaTypeOf(encoded)) {
      (_, 'image/jpeg') => _jpeg(encoded),
      (_, 'image/png') => _png(encoded),
      (_, 'image/webp') => _webP(encoded),
      _ => encoded,
    };
  } on RangeError catch (cause) {
    throw MediaUnreadable(cause);
  }
}

const _exifSignature = 'Exif\x00\x00';

/// Whether [bytes] holds [text] at [at].
bool _holds(Uint8List bytes, int at, String text) {
  if (at + text.length > bytes.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[at + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

/// A TIFF block naming only the orientation [tiff] names, or null where that
/// is upright or none.
Uint8List? _orientationOf(Uint8List tiff) {
  final orientation = img.ExifData.fromInputBuffer(img.InputBuffer(tiff))
      .imageIfd
      .orientation;
  if (orientation == null || orientation < 2 || orientation > 8) return null;
  final out = img.OutputBuffer();
  (img.ExifData()..imageIfd.orientation = orientation).write(out);
  return out.getBytes();
}

Uint8List _jpeg(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final out = BytesBuilder(copy: false)..add([0xFF, 0xD8]);
  var at = 2;
  while (at < bytes.length) {
    if (bytes[at] != 0xFF) throw const MediaUnreadable('no JPEG marker');
    final marker = bytes[at + 1];
    if (marker == 0xFF) {
      at++;
      continue;
    }
    // The end of the image: what a camera appends after it is not drawn.
    if (marker == 0xD9) break;
    var end = at + 2 + data.getUint16(at + 2);
    // A scan's compressed pixels follow its header, up to the next marker
    // that is neither a stuffed byte nor a restart.
    if (marker == 0xDA) {
      while (end < bytes.length &&
          !(bytes[end] == 0xFF &&
              end + 1 < bytes.length &&
              bytes[end + 1] != 0 &&
              bytes[end + 1] != 0xFF &&
              (bytes[end + 1] < 0xD0 || bytes[end + 1] > 0xD7))) {
        end++;
      }
    }
    final body = at + 4;
    final kept = switch (marker) {
      0xE0 => _holds(bytes, body, 'JFIF\x00'),
      0xE2 => _holds(bytes, body, 'ICC_PROFILE\x00'),
      // The colour transform of the pixels.
      0xEE => _holds(bytes, body, 'Adobe'),
      >= 0xE0 && <= 0xEF || 0xFE => false,
      _ => true,
    };
    if (kept) {
      out.add(Uint8List.sublistView(bytes, at, end));
    } else if (marker == 0xE1 && _holds(bytes, body, _exifSignature)) {
      final tiff = Uint8List.sublistView(
        bytes,
        body + _exifSignature.length,
        end,
      );
      if (_orientationOf(tiff) case final orientation?) {
        out
          ..add([0xFF, 0xE1, 0, 2 + _exifSignature.length + orientation.length])
          ..add(_exifSignature.codeUnits)
          ..add(orientation);
      }
    }
    at = end;
  }
  return (out..add([0xFF, 0xD9])).takeBytes();
}

/// The PNG chunks that hold pixels, their colours or their frames.
const _pngChunks = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'bKGD', 'sBIT', 'pHYs', //
  'iCCP', 'sRGB', 'gAMA', 'cHRM', 'cICP', 'mDCV', 'cLLI',
  'acTL', 'fcTL', 'fdAT',
};

Uint8List _png(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final out = BytesBuilder(copy: false)
    ..add(Uint8List.sublistView(bytes, 0, 8));
  for (var at = 8; at < bytes.length;) {
    final end = at + 12 + data.getUint32(at);
    final type = String.fromCharCodes(bytes, at + 4, at + 8);
    if (_pngChunks.contains(type)) {
      out.add(Uint8List.sublistView(bytes, at, end));
    } else if (type == 'eXIf') {
      final tiff = Uint8List.sublistView(bytes, at + 8, end - 4);
      if (_orientationOf(tiff) case final orientation?) {
        final chunk = [...'eXIf'.codeUnits, ...orientation];
        out
          ..add(_uint32(orientation.length, Endian.big))
          ..add(chunk)
          ..add(_uint32(getCrc32(chunk), Endian.big));
      }
    }
    if (type == 'IEND') break;
    at = end;
  }
  return out.takeBytes();
}

/// The WebP chunks that hold pixels, their colours or their frames.
const _webPChunks = {'VP8 ', 'VP8L', 'ALPH', 'ANIM', 'ANMF', 'ICCP'};

Uint8List _webP(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final out = BytesBuilder(copy: false)..add('WEBP'.codeUnits);
  Uint8List? extended;
  final fileEnd = 8 + data.getUint32(4, Endian.little);
  for (var at = 12; at < fileEnd;) {
    final size = data.getUint32(at + 4, Endian.little);
    // A chunk of an odd size is followed by one byte of padding.
    final end = at + 8 + size + size % 2;
    final type = String.fromCharCodes(bytes, at, at + 4);
    if (type == 'VP8X') {
      extended = bytes.sublist(at, end);
      // No Exif, 0x08, and no XMP, 0x04.
      extended[8] &= ~0x0C;
      out.add(extended);
    } else if (_webPChunks.contains(type)) {
      out.add(Uint8List.sublistView(bytes, at, end));
    } else if (type == 'EXIF' && extended != null) {
      // Some writers open the chunk as a JPEG's segment opens.
      final body = _holds(bytes, at + 8, _exifSignature) ? at + 14 : at + 8;
      final tiff = Uint8List.sublistView(bytes, body, at + 8 + size);
      if (_orientationOf(tiff) case final orientation?) {
        extended[8] |= 0x08;
        out
          ..add('EXIF'.codeUnits)
          ..add(_uint32(orientation.length, Endian.little))
          ..add(orientation);
      }
    }
    at = end;
  }
  final body = out.takeBytes();
  return Uint8List.fromList([
    ...'RIFF'.codeUnits,
    ..._uint32(body.length, Endian.little),
    ...body,
  ]);
}

Uint8List _uint32(int value, Endian endian) =>
    (ByteData(4)..setUint32(0, value, endian)).buffer.asUint8List();
