import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/l10n/app_localizations.dart';
import 'package:knowno/photo_import/src/allowance_words.dart';
import 'package:knowno/photo_import/src/extraction_client.dart';
import 'package:knowno/photo_import/src/failure.dart';

void main() {
  final ko = lookupAppLocalizations(const Locale('ko'));
  ExtractionAllowance free({required int limit, required int used}) =>
      ExtractionAllowance(
        limit: limit,
        period: LimitPeriod.month,
        used: used,
        photosAtOnce: 1,
        pdf: (pagesAtOnce: 1, megabytes: 10),
      );

  test('a plan of one photo at once says so while several are left', () {
    final nine = free(limit: 10, used: 1);
    expect(describePick(ko, nine), '한 번에 1장, 이번 달 9번 남았어요');
    expect(describeLeft(ko, nine), '한 번에 1장, 이번 달 9번 남았어요');
    // A PDF's line says how many pages are chosen in its own words.
    expect(describePickPages(ko, nine), '1쪽을 고를 수 있어요, 이번 달 9번 남았어요');
  });

  test('with one left it says only that', () {
    for (final one in [free(limit: 10, used: 9), free(limit: 1, used: 0)]) {
      expect(describePick(ko, one), '이번 달 1번 남았어요');
      expect(describeLeft(ko, one), '이번 달 1번 남았어요');
    }
  });
}
