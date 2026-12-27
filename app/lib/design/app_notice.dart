import 'package:flutter/material.dart';

import 'word_break.dart';

/// A notice at the foot of the screen saying [message], breaking a line only
/// between words. One that offers an undo is `showUndoSnackBar`'s.
class AppNotice extends SnackBar {
  AppNotice(String message, {super.key})
    : super(content: Text(keepWords(message), semanticsLabel: message));
}
