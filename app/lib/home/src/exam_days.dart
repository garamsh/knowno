import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../study/study.dart';

/// The study day it is, as a date at UTC midnight.
DateTime examToday(WidgetRef ref) {
  final zone = ref.read(studyZoneProvider);
  return studyDateOf(studyDayStart(ref.read(studyClockProvider)(), zone), zone);
}

/// The study days from [today] to the day before [date], each a date at UTC
/// midnight: none on the exam's day.
int examDaysLeft(DateTime date, DateTime today) =>
    date.difference(today).inDays;
