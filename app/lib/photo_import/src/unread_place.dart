import 'dart:ui';

/// A place on a photo the model could not read: the [line] that says so, the
/// [kind] of thing there, such as 필기, both in the service's words, and where
/// it is.
final class UnreadPlace {
  const UnreadPlace({required this.line, required this.kind, this.box});

  final String line;
  final String kind;

  /// The place, as parts of the upright photo's width and height from its top
  /// left; null where the service does not trust the place it was told.
  final Rect? box;

  /// The place [json] names, or null when it names none. A box outside the
  /// photo reads as none: the photo is then shown whole.
  static UnreadPlace? fromJson(Object? json) => switch (json) {
    {'line': final String line, 'kind': final String kind}
        when line.trim().isNotEmpty && kind.trim().isNotEmpty =>
      UnreadPlace(line: line, kind: kind, box: _box(json['box'])),
    _ => null,
  };

  Map<String, Object> toJson() => {
    'line': line,
    'kind': kind,
    if (box case final box?)
      'box': {'x': box.left, 'y': box.top, 'w': box.width, 'h': box.height},
  };

  static Rect? _box(Object? json) {
    if (json
        case {
          'x': final num x,
          'y': final num y,
          'w': final num w,
          'h': final num h,
        }
        when x >= 0 && y >= 0 && w > 0 && h > 0 && x < 1 && y < 1) {
      return Rect.fromLTWH(
        x.toDouble(),
        y.toDouble(),
        w.toDouble(),
        h.toDouble(),
      ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
    }
    return null;
  }
}

/// The places [json] lists, without what is none.
List<UnreadPlace> unreadPlaces(Object? json) => [
  if (json case final List<Object?> places)
    for (final place in places) ?UnreadPlace.fromJson(place),
];
