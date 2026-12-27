import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/theme.dart';

import '../contrast.dart';

void main() {
  for (final (name, colors) in [
    ('light', AppColors.light),
    ('dark', AppColors.dark),
  ]) {
    test(
      '$name: the white cards\' quiet text meets WCAG AA, and a progress bar 3:1 between its mastered and new parts',
      () {
        final card = colors.surface;
        // Text, at 4.5:1: the cards' quiet text on the white.
        expect(contrast(colors.muted, card), greaterThanOrEqualTo(4.5));
        // A bar, at 3:1: what is mastered against what is new.
        expect(
          contrast(colors.accent, colors.progressNew),
          greaterThanOrEqualTo(3),
        );
        // Control: the hairline track itself is not a mark, and fails 3:1 on
        // the white, so the check can fail.
        expect(contrast(colors.hairline, card), lessThan(3));
      },
    );

    test('$name: a notice\'s words and its action\'s meet WCAG AA', () {
      expect(contrast(colors.ink, colors.notice), greaterThanOrEqualTo(4.5));
      expect(
        contrast(colors.onNoticeButton, colors.noticeButton),
        greaterThanOrEqualTo(4.5),
      );
      final theme = name == 'light' ? lightTheme : darkTheme;
      expect(theme.snackBarTheme.backgroundColor, colors.notice);
      expect(theme.snackBarTheme.actionBackgroundColor, colors.noticeButton);
      expect(theme.snackBarTheme.actionTextColor, colors.onNoticeButton);
    });

    test(
      '$name: the labels of 홈\'s days meet WCAG AA on the ground, and what tells the days apart 3:1',
      () {
        for (final text in [
          colors.todayText,
          colors.dayText,
          colors.streakNumber,
        ]) {
          expect(contrast(text, colors.ground), greaterThanOrEqualTo(4.5));
        }
        // A day met against the ground, its check on it, and the ring of any
        // other against the ground and the day's own.
        for (final (mark, under) in [
          (colors.dayFull, colors.ground),
          (colors.dayCheck, colors.dayFull),
          (colors.dayRing, colors.ground),
          (colors.dayRing, colors.dayEmpty),
          (colors.todayRing, colors.ground),
          (colors.todayRing, colors.dayEmpty),
        ]) {
          expect(contrast(mark, under), greaterThanOrEqualTo(3));
        }
        // Control: the coral that fills today fails 4.5:1 on the light ground,
        // so the label cannot be drawn in it.
        if (name == 'light') {
          expect(contrast(colors.todayMark, colors.ground), lessThan(4.5));
        }
      },
    );
  }
}
