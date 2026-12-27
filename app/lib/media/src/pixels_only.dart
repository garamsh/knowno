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

/// What is kept of a file, written into one buffer as it is read.
final class _Kept {
  /// For [source]: at most its bytes, one orientation block, an end marker and
  /// a padding byte.
  _Kept(Uint8List source) : _out = Uint8List(source.length + 64);

  final Uint8List _out;

  /// How many bytes are kept so far.
  int length = 0;

  void add(List<int> part) {
    _out.setAll(length, part);
    length += part.length;
  }

  /// What is kept, itself and not a copy, so a byte of it can still be changed.
  Uint8List get bytes => Uint8List.sublistView(_out, 0, length);
}

/// Whether a JPEG segment holds pixels: the frames, 0xC0 to 0xCF but for the
/// reserved 0xC8, among them the Huffman (0xC4) and arithmetic (0xCC) tables,
/// then the scan, the quantization tables, the line count, the restart
/// interval, and a hierarchical file's two.
bool _isJpegPixels(int marker) =>
    marker >= 0xC0 && marker <= 0xCF && marker != 0xC8 ||
    marker >= 0xDA && marker <= 0xDF;

/// A JFIF segment's length without the small preview that may follow its
/// fields.
const _jfifSize = 16;

Uint8List _jpeg(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final kept = _Kept(bytes)..add([0xFF, 0xD8]);
  var oriented = false;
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
    // A marker that stands alone, with no length after it.
    if (marker == 0x01 || marker >= 0xD0 && marker <= 0xD8) {
      at += 2;
      continue;
    }
    final size = data.getUint16(at + 2);
    var end = at + 2 + size;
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
    RangeError.checkValidRange(at, end, bytes.length);
    final body = at + 4;
    if (_isJpegPixels(marker) ||
        marker == 0xE2 && _holds(bytes, body, 'ICC_PROFILE\x00') ||
        // The colour transform of the pixels.
        marker == 0xEE && _holds(bytes, body, 'Adobe')) {
      kept.add(Uint8List.sublistView(bytes, at, end));
    } else if (marker == 0xE0 &&
        size >= _jfifSize &&
        _holds(bytes, body, 'JFIF\x00')) {
      kept
        ..add([0xFF, 0xE0, 0, _jfifSize])
        ..add(Uint8List.sublistView(bytes, body, at + _jfifSize))
        // The width and the height of the preview.
        ..add([0, 0]);
    } else if (marker == 0xE1 &&
        !oriented &&
        _holds(bytes, body, _exifSignature)) {
      final tiff = Uint8List.sublistView(
        bytes,
        body + _exifSignature.length,
        end,
      );
      if (_orientationOf(tiff) case final orientation?) {
        oriented = true;
        kept
          ..add([0xFF, 0xE1, 0, 2 + _exifSignature.length + orientation.length])
          ..add(_exifSignature.codeUnits)
          ..add(orientation);
      }
    }
    at = end;
  }
  return (kept..add([0xFF, 0xD9])).bytes;
}

/// The PNG chunks that hold pixels, their colours or their frames.
const _pngChunks = {
  'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'bKGD', 'sBIT', 'pHYs', //
  'iCCP', 'sRGB', 'gAMA', 'cHRM', 'cICP', 'mDCV', 'cLLI',
  'acTL', 'fcTL', 'fdAT',
};

Uint8List _png(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final kept = _Kept(bytes)..add(Uint8List.sublistView(bytes, 0, 8));
  var oriented = false;
  for (var at = 8; at < bytes.length;) {
    final end = at + 12 + data.getUint32(at);
    final type = String.fromCharCodes(bytes, at + 4, at + 8);
    if (_pngChunks.contains(type)) {
      kept.add(Uint8List.sublistView(bytes, at, end));
    } else if (type == 'eXIf' && !oriented) {
      final tiff = Uint8List.sublistView(bytes, at + 8, end - 4);
      if (_orientationOf(tiff) case final orientation?) {
        oriented = true;
        final chunk = [...'eXIf'.codeUnits, ...orientation];
        kept
          ..add(_uint32(orientation.length, Endian.big))
          ..add(chunk)
          ..add(_uint32(getCrc32(chunk), Endian.big));
      }
    }
    if (type == 'IEND') break;
    at = end;
  }
  return kept.bytes;
}

/// The WebP chunks that hold pixels, their colours or their frames.
const _webPChunks = {'VP8 ', 'VP8L', 'ALPH', 'ANIM', 'ICCP'};

/// Those a frame of an animation holds after its own fields.
const _webPFrameChunks = {'VP8 ', 'VP8L', 'ALPH'};
const _webPFrameFields = 16;

/// Keeps the frame that is the chunk from [at] to [end]: its fields and its
/// pixels.
void _webPFrame(Uint8List bytes, ByteData data, int at, int end, _Kept kept) {
  final body = at + 8 + _webPFrameFields;
  RangeError.checkValidRange(at, body, end);
  final start = kept.length;
  // Its size, at byte 4, is written once it is known.
  kept.add(Uint8List.sublistView(bytes, at, body));
  for (var part = body; part < end;) {
    RangeError.checkValidRange(part, part + 8, end);
    final size = data.getUint32(part + 4, Endian.little);
    final partEnd = part + 8 + size;
    RangeError.checkValidRange(part, partEnd, end);
    if (_webPFrameChunks.contains(
      String.fromCharCodes(bytes, part, part + 4),
    )) {
      kept.add(Uint8List.sublistView(bytes, part, partEnd));
      if (size.isOdd) kept.add([0]);
    }
    part = partEnd + size % 2;
  }
  kept.bytes.setAll(start + 4, _uint32(kept.length - start - 8, Endian.little));
}

Uint8List _webP(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  // Its size, at byte 4, is written once it is known.
  final kept = _Kept(bytes)..add('RIFF\x00\x00\x00\x00WEBP'.codeUnits);
  // Where the byte that says what the file holds is kept, once there is one.
  int? flags;
  var oriented = false;
  final fileEnd = 8 + data.getUint32(4, Endian.little);
  for (var at = 12; at < fileEnd;) {
    final size = data.getUint32(at + 4, Endian.little);
    final end = at + 8 + size;
    RangeError.checkValidRange(at, end, bytes.length);
    final type = String.fromCharCodes(bytes, at, at + 4);
    if (type == 'ANMF') {
      _webPFrame(bytes, data, at, end, kept);
    } else if (type == 'VP8X' || _webPChunks.contains(type)) {
      final start = kept.length;
      kept.add(Uint8List.sublistView(bytes, at, end));
      // A chunk of an odd size is followed by one byte of padding.
      if (size.isOdd) kept.add([0]);
      if (type == 'VP8X' && size > 0) {
        flags = start + 8;
        // No Exif, 0x08, and no XMP, 0x04.
        kept.bytes[flags] &= ~0x0C;
      }
    } else if (type == 'EXIF' && flags != null && !oriented) {
      // Some writers open the chunk as a JPEG's segment opens.
      final body = _holds(bytes, at + 8, _exifSignature) ? at + 14 : at + 8;
      final tiff = Uint8List.sublistView(bytes, body, end);
      if (_orientationOf(tiff) case final orientation?) {
        oriented = true;
        kept.bytes[flags] |= 0x08;
        kept
          ..add('EXIF'.codeUnits)
          ..add(_uint32(orientation.length, Endian.little))
          ..add(orientation);
      }
    }
    // Some writers leave out the padding of the last chunk.
    at = end + size % 2;
  }
  final file = kept.bytes;
  ByteData.sublistView(file).setUint32(4, file.length - 8, Endian.little);
  return file;
}

Uint8List _uint32(int value, Endian endian) =>
    (ByteData(4)..setUint32(0, value, endian)).buffer.asUint8List();
