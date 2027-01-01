import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/study/src/study_time.dart';
import 'package:knowno/study/src/time_goal.dart';

// supabase/fixtures/study-day/time-goal.json, which
// web/src/features/study/__tests__/time-goal.test.ts reads too.
void main() {
  final fixture = jsonDecode(
    File('../supabase/fixtures/study-day/time-goal.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('the day a picked time makes', () {
    for (final row in (fixture['days'] as List).cast<Map<String, dynamic>>()) {
      test(row['name'] as String, () {
        final {'due': due, 'unstarted': unstarted, 'pace': pace} =
            row['basis'] as Map<String, dynamic>;
        final TimeBasis basis = (
          due: (
            today: due['today'] as int,
            overdue: due['overdue'] as int,
            week: due['week'] as int,
          ),
          unstarted: unstarted as int,
          pace: Pace(
            reviewMs: pace['reviewMs'] as int,
            firstMs: pace['firstMs'] as int,
          ),
        );
        final minutes = row['minutes'] as int;

        expect(reviewLimitOf(minutes, basis.pace), row['limit']);
        final day = timeDayOf(minutes, basis);
        expect({
          'reviews': day.reviews,
          'fresh': day.fresh,
          'minutes': day.minutes,
          'stretched': day.stretched,
        }, row['day']);
        final preview = timePreviewOf(minutes, basis);
        expect({'cards': preview.cards, 'all': preview.all}, row['preview']);
      });
    }
  });

  group('the ask about the picked time', () {
    for (final row in (fixture['asks'] as List).cast<Map<String, dynamic>>()) {
      test(row['name'] as String, () {
        final days = <AskDay>[
          for (final day in (row['days'] as List).cast<Map<String, dynamic>>())
            for (var i = 0; i < (day['times'] as int); i++)
              (
                cards: day['cards'] as int,
                goal: day['goal'] as int,
                met: day['met'] as bool,
              ),
        ];
        final ask = timeAskOf(
          row['chosen'] as int,
          days,
          due: row['due'] as int,
          limit: row['limit'] as int,
        );

        expect(
          ask == null
              ? null
              : {'way': ask.up ? 'up' : 'down', 'minutes': ask.minutes},
          row['ask'],
        );
      });
    }
  });
}
