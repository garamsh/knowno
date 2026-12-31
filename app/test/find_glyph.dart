import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_icon.dart';

/// Finds each [AppIcon] that draws [glyph].
Finder findGlyph(AppGlyph glyph) => find.byWidgetPredicate(
  (widget) => widget is AppIcon && widget.glyph == glyph,
);
