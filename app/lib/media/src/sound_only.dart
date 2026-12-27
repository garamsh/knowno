import 'dart:typed_data';

import 'failure.dart';

/// [encoded], an MPEG-4, MP3 or ADTS AAC file, holding only its sound and what
/// plays it, the compressed sound as it was. An MPEG-4 file keeps its length:
/// every other part of it is blanked in place, so the sound stays where the
/// file says it is. Of the others only the frames are kept. Throws
/// [MediaUnreadable] for a file cut short, or whose sound cannot be told apart.
///
/// `supabase/fixtures/sound/` holds this and the web's `sound-only.ts` to one
/// result.
Uint8List soundOnly(Uint8List encoded) {
  try {
    return _Mpeg4.opens(encoded) ? _Mpeg4(encoded).blanked() : _frames(encoded);
  } on RangeError catch (cause) {
    throw MediaUnreadable(cause);
  }
}

/// A box of an MPEG-4 file: its type, and where it, its body and what follows
/// it start.
typedef _Box = ({String type, int start, int body, int end});

final class _Mpeg4 {
  _Mpeg4(Uint8List encoded) : this._(Uint8List.fromList(encoded));

  _Mpeg4._(this._bytes) : _data = ByteData.sublistView(_bytes);

  final Uint8List _bytes;
  final ByteData _data;

  /// Where the file holds its sound: each run of samples, start and end.
  final _sound = <(int, int)>[];

  /// The ids of the file's sound tracks, each with the size of a fragment's
  /// sample that states none.
  final _tracks = <int, int>{};

  static bool opens(Uint8List bytes) =>
      bytes.length >= 8 && String.fromCharCodes(bytes, 4, 8) == 'ftyp';

  /// The boxes kept in each box, in the file, `''`, and in a sample
  /// description, `'entry'`. Any other is blanked.
  static const _kept = {
    '': {'ftyp', 'styp', 'moov', 'moof', 'mdat', 'sidx'},
    'moov': {'mvhd', 'trak', 'mvex', 'iods'},
    'trak': {'tkhd', 'edts', 'mdia'},
    'edts': {'elst'},
    'mdia': {'mdhd', 'hdlr', 'elng', 'minf'},
    'minf': {'smhd', 'dinf', 'stbl'},
    'stbl': {
      'stsd', 'stts', 'ctts', 'stsc', 'stsz', 'stz2', 'stco', 'co64', //
      'stss', 'sdtp', 'sgpd', 'sbgp', 'subs', 'saiz', 'saio',
    },
    'entry': {
      'esds', 'alac', 'dac3', 'dec3', 'dac4', 'dfLa', 'dOps', 'pcmC', //
      'wave', 'enda', 'chan', 'chnl', 'srat', 'btrt', _terminator,
    },
    'wave': {'frma', 'mp4a', 'esds', 'alac', 'enda', 'chan', _terminator},
    'mvex': {'mehd', 'trex'},
    'moof': {'mfhd', 'traf'},
    'traf': {
      'tfhd', 'tfdt', 'trun', 'sdtp', 'sgpd', 'sbgp', 'subs', 'saiz', //
      'saio',
    },
  };

  /// The type of the empty box that ends a QuickTime list.
  static const _terminator = '\x00\x00\x00\x00';

  Uint8List blanked() {
    final file = _boxes(0, _bytes.length);
    final movie = _only(file, 'moov');
    for (final track in _in(movie, 'trak')) {
      _readTrack(track);
    }
    if (_tracks.isEmpty) throw const MediaUnreadable('no sound track');
    for (final extension in _in(movie, 'mvex')) {
      for (final box in _in(extension, 'trex')) {
        final id = _data.getUint32(box.body + 4);
        if (_tracks.containsKey(id)) {
          _tracks[id] = _data.getUint32(box.body + 16);
        } else {
          _blank(box);
        }
      }
    }
    for (final fragment in file.where((box) => box.type == 'moof')) {
      _readFragment(fragment);
    }
    _keepEach('', file);
    _keepSoundIn([...file.where((box) => box.type == 'mdat')]);
    return _bytes;
  }

  /// The boxes that fill [start] to [end] exactly, or but for the few bytes
  /// QuickTime may leave after them where [padded].
  List<_Box> _boxes(int start, int end, {bool padded = false}) {
    final boxes = <_Box>[];
    for (var at = start; at < end;) {
      if (padded && end - at < 8) break;
      var body = at + 8;
      var size = _data.getUint32(at);
      if (size == 1) {
        body += 8;
        size = _data.getUint32(at + 8) * 0x100000000 + _data.getUint32(at + 12);
      } else if (size == 0) {
        size = end - at;
      }
      if (at + size < body || at + size > end) {
        throw const MediaUnreadable('a box passes the end of what holds it');
      }
      final type = String.fromCharCodes(_bytes, at + 4, at + 8);
      boxes.add((type: type, start: at, body: body, end: at + size));
      at += size;
    }
    return boxes;
  }

  Iterable<_Box> _in(_Box box, String type) =>
      _boxes(box.body, box.end).where((inner) => inner.type == type);

  static _Box _only(Iterable<_Box> boxes, String type) {
    final found = [...boxes.where((box) => box.type == type)];
    if (found.length != 1) throw MediaUnreadable('${found.length} $type boxes');
    return found.single;
  }

  void _blank(_Box box) {
    _bytes
      ..setAll(box.start + 4, 'free'.codeUnits)
      ..fillRange(box.body, box.end, 0);
  }

  /// Blanks what the boxes of [parent], from [start] to [end], hold beside the
  /// sound, and what follows them.
  void _keepIn(String parent, int start, int end) {
    final boxes = _boxes(start, end, padded: true);
    _keepEach(parent, boxes);
    _bytes.fillRange(boxes.isEmpty ? start : boxes.last.end, end, 0);
  }

  /// Blanks what [boxes] of [parent] hold beside the sound.
  void _keepEach(String parent, List<_Box> boxes) {
    for (final box in boxes) {
      if (!_kept[parent]!.contains(box.type)) {
        _blank(box);
      } else if (_kept.containsKey(box.type)) {
        _keepIn(box.type, box.body, box.end);
      } else if (box.type case 'mvhd' || 'tkhd' || 'mdhd') {
        // When it was made and changed, in 8 bytes each from version 1.
        final times = _bytes[box.body] == 0 ? 8 : 16;
        _bytes.fillRange(box.body + 4, box.body + 4 + times, 0);
      } else if (box.type == 'hdlr') {
        // The name after the track's type.
        _bytes.fillRange(box.body + 24, box.end, 0);
      } else if (box.type == 'dinf') {
        _keepReferences(box);
      } else if (box.type == 'stsd') {
        _keepDescriptions(box);
      } else if (box.type == _terminator) {
        _bytes.fillRange(box.body, box.end, 0);
      }
    }
  }

  /// Blanks what the references of [information] name: the sound is in the
  /// file itself, which their flags state.
  void _keepReferences(_Box information) {
    final references = _only(_boxes(information.body, information.end), 'dref');
    for (final box in _boxes(references.body + 8, references.end)) {
      _bytes.fillRange(box.body + 4, box.end, 0);
    }
  }

  /// Blanks what the sample descriptions of [table] hold beside what decodes
  /// the sound.
  void _keepDescriptions(_Box table) {
    for (final entry in _boxes(table.body + 8, table.end, padded: true)) {
      // Only a table of version 0 holds QuickTime's longer entries.
      final version = _bytes[table.body] == 0
          ? _data.getUint16(entry.body + 8)
          : 0;
      final start =
          entry.body +
          switch (version) {
            0 => 28,
            1 => 44,
            2 => 64,
            _ => throw const MediaUnreadable('an entry of an unknown version'),
          };
      if (_boxes(start, entry.end, padded: true).any((b) => b.type == 'sinf')) {
        throw const MediaUnreadable('an encrypted sound');
      }
      _keepIn('entry', start, entry.end);
    }
  }

  /// Blanks what [media] hold outside [_sound].
  void _keepSoundIn(List<_Box> media) {
    _sound.sort((a, b) => a.$1.compareTo(b.$1));
    var next = 0;
    for (final box in media) {
      var blankFrom = box.body;
      for (; next < _sound.length && _sound[next].$1 < box.end; next++) {
        final (start, end) = _sound[next];
        if (start < box.body || end > box.end) {
          throw const MediaUnreadable('the sound is not where the file says');
        }
        if (start > blankFrom) _bytes.fillRange(blankFrom, start, 0);
        if (end > blankFrom) blankFrom = end;
      }
      _bytes.fillRange(blankFrom, box.end, 0);
    }
    if (next < _sound.length) {
      throw const MediaUnreadable('the sound is not where the file says');
    }
  }

  void _addSound(int start, int size) {
    if (size > 0) _sound.add((start, start + size));
  }

  /// Notes where the sound of [track] is, or blanks a track of another kind,
  /// such as the names of a file's chapters.
  void _readTrack(_Box track) {
    final media = _only(_in(track, 'mdia'), 'mdia');
    final handler = _only(_in(media, 'hdlr'), 'hdlr');
    final kind = String.fromCharCodes(
      _bytes,
      handler.body + 8,
      handler.body + 12,
    );
    if (kind != 'soun') return _blank(track);
    final header = _only(_in(track, 'tkhd'), 'tkhd');
    final id = _data.getUint32(
      header.body + (_bytes[header.body] == 0 ? 12 : 20),
    );
    _tracks[id] = 0;
    final information = _only(_in(media, 'minf'), 'minf');
    final table = _only(_in(information, 'stbl'), 'stbl');
    final boxes = _boxes(table.body, table.end);
    final sizeOf = _sampleSizes(boxes);
    final runs = _only(boxes, 'stsc').body;
    final runCount = _data.getUint32(runs + 4);
    final wide = boxes.any((box) => box.type == 'co64');
    final chunks = _only(boxes, wide ? 'co64' : 'stco').body;
    final chunkCount = _data.getUint32(chunks + 4);
    var sample = 0;
    var run = 0;
    for (var chunk = 0; chunk < chunkCount; chunk++) {
      // A run of chunks holds until the first chunk, from 1, of the next.
      while (run + 1 < runCount &&
          _data.getUint32(runs + 8 + (run + 1) * 12) <= chunk + 1) {
        run++;
      }
      final samples = _data.getUint32(runs + 8 + run * 12 + 4);
      final size = sizeOf(sample, samples);
      sample += samples;
      _addSound(
        wide
            ? _data.getUint32(chunks + 8 + chunk * 8) * 0x100000000 +
                  _data.getUint32(chunks + 12 + chunk * 8)
            : _data.getUint32(chunks + 8 + chunk * 4),
        size,
      );
    }
  }

  /// The size of a number of samples from the first of them, by a sample
  /// table's [boxes].
  int Function(int first, int samples) _sampleSizes(List<_Box> boxes) {
    final compact = boxes.any((box) => box.type == 'stz2');
    final box = _only(boxes, compact ? 'stz2' : 'stsz');
    final count = _data.getUint32(box.body + 8);
    final sizes = box.body + 12;
    final same = compact ? 0 : _data.getUint32(box.body + 4);
    final sizeAt = switch (compact ? _bytes[box.body + 7] : 32) {
      4 => (int i) => _bytes[sizes + i ~/ 2] >> (i.isEven ? 4 : 0) & 0xF,
      8 => (int i) => _bytes[sizes + i],
      16 => (int i) => _data.getUint16(sizes + i * 2),
      32 => (int i) => _data.getUint32(sizes + i * 4),
      _ => throw const MediaUnreadable('samples of an unknown size'),
    };
    return (first, samples) {
      if (first + samples > count) {
        throw const MediaUnreadable('a chunk holds a sample of no size');
      }
      if (same != 0) return samples * same;
      var size = 0;
      for (var i = first; i < first + samples; i++) {
        size += sizeAt(i);
      }
      return size;
    };
  }

  /// Notes where the sound of [fragment] is, and blanks its other tracks.
  void _readFragment(_Box fragment) {
    // Where a track's samples start when it does not say.
    var follows = fragment.start;
    for (final track in _in(fragment, 'traf')) {
      final header = _only(_in(track, 'tfhd'), 'tfhd').body;
      final flags = _data.getUint32(header) & 0xFFFFFF;
      final id = _data.getUint32(header + 4);
      var at = header + 8;
      var base = flags & 0x20000 != 0 ? fragment.start : follows;
      if (flags & 0x1 != 0) {
        base = _data.getUint32(at) * 0x100000000 + _data.getUint32(at + 4);
        at += 8;
      }
      if (flags & 0x2 != 0) at += 4;
      if (flags & 0x8 != 0) at += 4;
      final sameSize = flags & 0x10 != 0
          ? _data.getUint32(at)
          : _tracks[id] ?? 0;
      var start = base;
      for (final run in _in(track, 'trun')) {
        final runFlags = _data.getUint32(run.body) & 0xFFFFFF;
        final samples = _data.getUint32(run.body + 4);
        var entry = run.body + 8;
        if (runFlags & 0x1 != 0) {
          start = base + _data.getInt32(entry);
          entry += 4;
        }
        if (runFlags & 0x4 != 0) entry += 4;
        var size = 0;
        if (runFlags & 0x200 == 0) {
          size = samples * sameSize;
        } else {
          // Each sample states its length, its size, its flags and its shift,
          // where the run has them.
          if (runFlags & 0x100 != 0) entry += 4;
          final stride =
              [
                for (final flag in [0x100, 0x200, 0x400, 0x800])
                  if (runFlags & flag != 0) 4,
              ].length *
              4;
          for (var i = 0; i < samples; i++) {
            size += _data.getUint32(entry + i * stride);
          }
        }
        if (_tracks.containsKey(id)) _addSound(start, size);
        start += size;
      }
      follows = start;
      if (!_tracks.containsKey(id)) _blank(track);
    }
  }
}

/// The MP3 or ADTS AAC frames of [bytes], one after another. A frame cut
/// short at the end, a fraction of a second, is left out.
Uint8List _frames(Uint8List bytes) {
  final out = BytesBuilder(copy: false);
  int? stream;
  var following = false;
  for (var at = 0; at < bytes.length;) {
    if (_tagSize(bytes, at) case final size?) {
      at += size;
      following = false;
      continue;
    }
    final frame = _frameAt(bytes, at);
    final end = at + (frame?.size ?? 0);
    // Bytes that only look like a frame are not followed by another.
    if (frame != null &&
        frame.stream == (stream ?? frame.stream) &&
        end <= bytes.length &&
        (following ||
            end == bytes.length ||
            _tagSize(bytes, end) != null ||
            _frameAt(bytes, end)?.stream == frame.stream)) {
      out.add(Uint8List.sublistView(bytes, at, end));
      stream = frame.stream;
      following = true;
      at = end;
    } else {
      following = false;
      at++;
    }
  }
  if (out.isEmpty) throw const MediaUnreadable('no sound frame');
  return out.takeBytes();
}

/// The size of the ID3v2 tag at [at], with its header; null where none is.
int? _tagSize(Uint8List bytes, int at) {
  if (at + 10 > bytes.length ||
      String.fromCharCodes(bytes, at, at + 3) != 'ID3') {
    return null;
  }
  var size = 0;
  for (var i = 6; i < 10; i++) {
    size = size << 7 | bytes[at + i] & 0x7F;
  }
  // A footer repeats the header.
  return size + (bytes[at + 5] & 0x10 == 0 ? 10 : 20);
}

/// The bit rates of MP3 frames, in kbit/s, by what the header states from 1:
/// layers I, II and III of MPEG-1, then layer I and the others of MPEG-2.
const _bitRates = [
  [32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
  [32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
  [32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
  [32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
  [8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
];

/// The size of the MP3 or ADTS AAC frame whose header is at [at], and what
/// every frame of its stream shares; null where no frame's header is.
({int size, int stream})? _frameAt(Uint8List bytes, int at) {
  if (at + 7 > bytes.length || bytes[at] != 0xFF) return null;
  final [_, second, third, fourth, fifth, sixth, _] = Uint8List.sublistView(
    bytes,
    at,
    at + 7,
  );
  // All but whether a checksum follows the header.
  final kind = second & 0xFE;
  if (kind & 0xF6 == 0xF0) {
    final size = (fourth & 0x3) << 11 | fifth << 3 | sixth >> 5;
    if (size <= 7 || third >> 2 & 0xF > 12) return null;
    return (size: size, stream: kind << 8 | third & 0xFC);
  }
  final version = second >> 3 & 0x3;
  final layer = 4 - (second >> 1 & 0x3);
  final rate = third >> 4;
  final sampling = third >> 2 & 0x3;
  if (second & 0xE0 != 0xE0 ||
      version == 1 ||
      layer == 4 ||
      rate == 0 ||
      rate == 15 ||
      sampling == 3) {
    return null;
  }
  final first = version == 3;
  final hertz =
      const [44100, 48000, 32000][sampling] ~/
      (first ? 1 : (version == 2 ? 2 : 4));
  final bits =
      _bitRates[first ? layer - 1 : (layer == 1 ? 3 : 4)][rate - 1] * 1000;
  final padding = third >> 1 & 0x1;
  return (
    size: switch (layer) {
      1 => (12 * bits ~/ hertz + padding) * 4,
      3 when !first => 72 * bits ~/ hertz + padding,
      _ => 144 * bits ~/ hertz + padding,
    },
    stream: kind << 8 | third & 0x0C,
  );
}
