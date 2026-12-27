import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'pdf_source.dart';

/// The long side, in pixels, a page is drawn at to be chosen by.
const pagePictureLongSide = 480;

/// Small pictures of a PDF's pages, each drawn once it is asked for, one at a
/// time and the one asked for last first, so the pages scrolled to do not wait
/// for those scrolled past.
final class PagePictures extends ChangeNotifier {
  PagePictures(this._pages);

  final PdfPages _pages;
  final _drawn = <int, ImageProvider?>{};
  final _asked = <int>{};
  var _drawing = false;
  var _disposed = false;

  /// The picture of the page numbered [page]; null until it is drawn, and for
  /// one that cannot be.
  ImageProvider? of(int page) => _drawn[page];

  void ask(int page) {
    if (_drawn.containsKey(page)) return;
    _asked
      ..remove(page)
      ..add(page);
    unawaited(_draw());
  }

  /// Asks for [page] no more, as it has scrolled away.
  void leave(int page) => _asked.remove(page);

  Future<void> _draw() async {
    if (_drawing) return;
    _drawing = true;
    while (_asked.isNotEmpty && !_disposed) {
      final page = _asked.last;
      _asked.remove(page);
      try {
        final drawn = await _pages.draw(page, longSide: pagePictureLongSide);
        _drawn[page] = MemoryImage(drawn.bytes);
      } on PageNotDrawn {
        _drawn[page] = null;
      }
      if (!_disposed) notifyListeners();
    }
    _drawing = false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
