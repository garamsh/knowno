import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'model.dart';
import 'providers.dart';

/// The image [id] names, covering its box, read from the device or else
/// downloaded and kept; [fallback] while it is read and when it cannot be.
class MediaImage extends ConsumerStatefulWidget {
  const MediaImage(
    this.id, {
    super.key,
    required this.fallback,
    this.decodeWidth,
  });

  final MediaId id;
  final Widget fallback;

  /// The width in pixels to decode the image at, keeping its aspect ratio, or
  /// null for its own.
  final int? decodeWidth;

  @override
  ConsumerState<MediaImage> createState() => _MediaImageState();
}

class _MediaImageState extends ConsumerState<MediaImage> {
  late Future<Uint8List?> _bytes = _read();

  Future<Uint8List?> _read() => ref.read(mediaStoreProvider).read(widget.id);

  /// The image now drawn, and the bytes it is of.
  (Uint8List, ImageProvider)? _drawn;

  ImageProvider _imageOf(Uint8List bytes) {
    if (_drawn case (final of, final image)
        when identical(of, bytes) && _drawnWidth == widget.decodeWidth) {
      return image;
    }
    _drop();
    _drawnWidth = widget.decodeWidth;
    final image = ResizeImage.resizeIfNeeded(
      widget.decodeWidth,
      null,
      MemoryImage(bytes),
    );
    _drawn = (bytes, image);
    return image;
  }

  int? _drawnWidth;

  /// Takes the image drawn out of the image cache. Each read gives new bytes,
  /// so no later widget finds it there, where it would only keep the file's
  /// bytes in memory.
  void _drop() => unawaited(_drawn?.$2.evict());

  @override
  void didUpdateWidget(MediaImage old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _bytes = _read();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _bytes,
    builder: (context, snapshot) => switch (snapshot.data) {
      final bytes? => Image(
        image: _imageOf(bytes),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => widget.fallback,
      ),
      null => widget.fallback,
    },
  );
}
