import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'failure.dart';
import 'photo.dart';
import 'photo_source.dart';

/// One photo gathered for an import, held in memory until cards are made.
final class GatheredPhoto {
  GatheredPhoto._(this._prepare);

  final PickedPhoto _prepare;

  /// The photo being prepared, or prepared; it is prepared only once.
  late final Future<JpegPhoto> _prepared = _prepare();

  /// The quarter turns clockwise the user gave it, 0 to 3.
  int get turns => _turns;
  int _turns = 0;

  /// The photo as it was taken, which is drawn [turns] round; null until it is
  /// prepared.
  ImageProvider? get image => _image;
  ImageProvider? _image;

  /// The photo as the user turned it, for the import to take. It is turned
  /// only then, and once, so turning it loses nothing of it on the way.
  Future<JpegPhoto> taken() async {
    final photo = await _prepared;
    return _turns == 0 ? photo : turnPhoto(photo, _turns);
  }
}

/// The photos gathered before cards are made of them, in the order they will
/// be read. Nothing of them is written to the device or sent.
final class GatheredPhotos extends ChangeNotifier {
  final _photos = <GatheredPhoto>[];
  List<GatheredPhoto> get photos => List.unmodifiable(_photos);

  /// The place in [photos] of the one shown large.
  int get shown => _photos.indexOf(_shown ?? _photos.first);
  GatheredPhoto? _shown;

  /// Why a photo was left out, for the screen to say once.
  PhotoImportFailure? failure;

  var _preparing = false;
  var _disposed = false;

  /// Adds [picked] after the others, and shows the first of them.
  void add(List<PickedPhoto> picked) {
    if (picked.isEmpty) return;
    final added = [for (final photo in picked) GatheredPhoto._(photo)];
    _photos.addAll(added);
    _shown = added.first;
    notifyListeners();
    unawaited(_prepareAll());
  }

  void show(int index) {
    _shown = _photos[index];
    notifyListeners();
  }

  /// Turns the photo shown a quarter clockwise.
  void turn() {
    final photo = _photos[shown];
    photo._turns = (photo._turns + 1) % 4;
    notifyListeners();
  }

  /// Leaves out the photo shown; the one after it, or else the last, is then
  /// shown.
  void removeShown() => _remove(_photos[shown]);

  /// Puts the photo at [from] at [to], and shows it.
  void move(int from, int to) {
    final photo = _photos.removeAt(from);
    _photos.insert(to, photo);
    _shown = photo;
    notifyListeners();
  }

  void _remove(GatheredPhoto photo) {
    final at = _photos.indexOf(photo);
    if (at < 0) return;
    _photos.removeAt(at);
    if (identical(_shown, photo)) {
      _shown = _photos.elementAtOrNull(at) ?? _photos.lastOrNull;
    }
    notifyListeners();
  }

  /// Prepares the photos one after another, so they are not all decoded at
  /// once, and leaves out each that cannot be read.
  Future<void> _prepareAll() async {
    if (_preparing) return;
    _preparing = true;
    try {
      while (true) {
        final next = _photos.where((photo) => photo._image == null).firstOrNull;
        if (next == null || _disposed) break;
        try {
          final photo = await next._prepared;
          next._image = MemoryImage(photo.bytes);
          if (!_disposed) notifyListeners();
        } on PhotoImportFailure catch (cause) {
          if (_disposed) break;
          failure = cause;
          _remove(next);
        }
      }
    } finally {
      _preparing = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
