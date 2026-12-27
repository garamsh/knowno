import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photo.dart';

/// Where the picker's copies of the PDFs picked lie, those that may still be on
/// the device.
const pickedPdfsKey = 'pickedPdfs';

/// Why a PDF cannot be opened.
enum PdfRefusal {
  /// It asks for a password.
  password,

  /// It is broken, or not a PDF, or the device cannot draw one.
  unreadable,
}

/// A PDF that cannot be opened, for [refusal].
final class PdfRefused implements Exception {
  const PdfRefused(this.refusal);

  final PdfRefusal refusal;

  @override
  String toString() => 'PdfRefused: ${refusal.name}';
}

/// A page of a PDF that cannot be drawn, though the file opened.
final class PageNotDrawn implements Exception {
  const PageNotDrawn();
}

/// How the user picks a PDF: the device's file picker, which a test replaces.
abstract interface class PdfSource {
  /// The file picked; null when the picker is cancelled. Throws [PdfRefused].
  Future<PickedPdf?> pick();

  /// Forgets every file picked that the device still keeps for the app.
  Future<void> forget();
}

/// A PDF picked and not opened yet, so one too large is told by its [bytes]
/// alone.
abstract interface class PickedPdf {
  String get name;

  /// The file's size.
  int get bytes;

  /// Opens the file. Throws [PdfRefused], and then the file is forgotten.
  Future<PdfPages> open();

  /// Forgets the file, which is not opened.
  Future<void> forget();
}

/// An open PDF, whose pages the device draws; the file itself goes nowhere.
abstract interface class PdfPages {
  /// How many pages it has, at least one.
  int get count;

  /// The page numbered [page], from 1, [longSide] pixels on its long side.
  /// Throws [PageNotDrawn].
  Future<JpegPhoto> draw(int page, {required int longSide});

  /// Lets the file go, after which no page is drawn.
  Future<void> close();
}

/// The device's file picker through `file_picker`, and the system's own PDF
/// drawing behind a channel (`MainActivity.kt`, `AppDelegate.swift`).
final class DevicePdfSource implements PdfSource {
  const DevicePdfSource(
    this._preferences, {
    @visibleForTesting this._pick = _pickFile,
  });

  /// Device storage opened to cache [pickedPdfsKey].
  final SharedPreferencesWithCache _preferences;
  final Future<DevicePdf?> Function() _pick;

  static Future<DevicePdf?> _pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    return file == null
        ? null
        : DevicePdf(file.path, file.name, await file.length() ?? 0);
  }

  /// The copies noted that are still there: one closed or refused is deleted.
  Iterable<String> get _copies =>
      (_preferences.getStringList(pickedPdfsKey) ?? const []).where(
        (path) => File(path).existsSync(),
      );

  @override
  Future<PickedPdf?> pick() async {
    try {
      final picked = await _pick();
      if (picked?._copy case final copy?) {
        await _preferences.setStringList(pickedPdfsKey, [..._copies, copy]);
      }
      return picked;
    } on PlatformException {
      throw const PdfRefused(PdfRefusal.unreadable);
    } on IOException {
      throw const PdfRefused(PdfRefusal.unreadable);
    }
  }

  @override
  Future<void> forget() async {
    for (final copy in _copies.toList()) {
      await _delete(copy);
    }
    final left = _copies.toList();
    left.isEmpty
        ? await _preferences.remove(pickedPdfsKey)
        : await _preferences.setStringList(pickedPdfsKey, left);
  }
}

/// Deletes the copy at [path], which may be gone already.
Future<void> _delete(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    // One still there goes when the account signs out.
  }
}

const _channel = MethodChannel('app.knowno/pdf');

/// A PDF the device's file picker handed over.
final class DevicePdf implements PickedPdf {
  const DevicePdf(this._path, this.name, this.bytes);

  /// Where the picker's copy of the file lies; null where it made none.
  final String? _path;

  @override
  final String name;

  @override
  final int bytes;

  @override
  Future<PdfPages> open() async {
    try {
      return await _open();
    } on PdfRefused {
      await forget();
      rethrow;
    }
  }

  /// The picker's copy. Android's and iOS's pickers make one each time; any
  /// other hands over the user's own file.
  String? get _copy => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => _path,
    _ => null,
  };

  @override
  Future<void> forget() async {
    if (_copy case final copy?) await _delete(copy);
  }

  Future<PdfPages> _open() async {
    final path = _path;
    if (path == null) throw const PdfRefused(PdfRefusal.unreadable);
    try {
      final opened = await _channel.invokeMapMethod<String, Object?>('open', {
        'path': path,
      });
      if (opened case {'file': final int file, 'pages': final int pages}) {
        return _DevicePages(file, pages);
      }
    } on PlatformException catch (error) {
      throw PdfRefused(
        error.code == 'password' ? PdfRefusal.password : PdfRefusal.unreadable,
      );
    } on MissingPluginException {
      // A system with no drawing of its own.
    }
    throw const PdfRefused(PdfRefusal.unreadable);
  }
}

final class _DevicePages implements PdfPages {
  const _DevicePages(this._file, this.count);

  final int _file;

  @override
  final int count;

  @override
  Future<JpegPhoto> draw(int page, {required int longSide}) async {
    try {
      final drawn = await _channel.invokeMapMethod<String, Object?>('draw', {
        'file': _file,
        'page': page - 1,
        'longSide': longSide,
      });
      if (drawn
          case {
            'jpeg': final Uint8List jpeg,
            'width': final int width,
            'height': final int height,
          }
          when jpeg.length <= maxPhotoBytes) {
        return JpegPhoto.stored(jpeg, width, height);
      }
    } on PlatformException {
      // Told as any page that is not drawn.
    }
    throw const PageNotDrawn();
  }

  @override
  Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close', _file);
    } on PlatformException {
      // Nothing is drawn from it any more all the same.
    }
  }
}
