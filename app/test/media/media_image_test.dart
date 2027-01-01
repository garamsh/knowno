import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:knowno/media/media.dart';

/// A store that gives new bytes on each read, as one reading files does.
class _Store extends Fake implements MediaStore {
  @override
  Future<Uint8List?> read(MediaId id) async =>
      img.encodePng(img.Image(width: 20, height: 20));
}

void main() {
  testWidgets('an image leaves the image cache with the widget that drew it', (
    tester,
  ) async {
    final cache = PaintingBinding.instance.imageCache..clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [mediaStoreProvider.overrideWithValue(_Store())],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: MediaImage(
            MediaId('m'),
            decodeWidth: 10,
            fallback: SizedBox(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(cache.pendingImageCount + cache.currentSize, 1);

    await tester.pumpWidget(const SizedBox());
    expect(cache.pendingImageCount + cache.currentSize, 0);
  });
}
