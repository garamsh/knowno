import '../../l10n/app_localizations.dart';
import 'extraction_client.dart';
import 'failure.dart';

/// How much of [allowance] is left, after that one photo is taken at once
/// where several are left to a plan that takes one; null where no limit
/// applies.
String? describeLeft(AppLocalizations l10n, ExtractionAllowance allowance) {
  final left = _left(l10n, allowance);
  return allowance.photosAtOnce == 1 && (allowance.left ?? 0) > 1
      ? '${l10n.photoOneAtOnce}, $left'
      : left;
}

String? _left(AppLocalizations l10n, ExtractionAllowance allowance) =>
    switch ((allowance.left, allowance.period)) {
      (null, _) => null,
      (final left?, LimitPeriod.month) when allowance.single =>
        l10n.photoTurnsLeftMonth(left),
      (final left?, LimitPeriod.day) when allowance.single =>
        l10n.photoTurnsLeftToday(left),
      (final left?, LimitPeriod.month) => l10n.photosLeftMonth(left),
      (final left?, LimitPeriod.day) => l10n.photosLeftDay(left),
    };

/// How many photos may be gathered under [allowance], and how much of it is
/// left.
String describePick(AppLocalizations l10n, ExtractionAllowance? allowance) {
  final atOnce = l10n.photosAtOnce(
    allowance?.photosAtOnce ?? ExtractionAllowance.defaultPhotosAtOnce,
  );
  final left = allowance == null ? null : describeLeft(l10n, allowance);
  return switch (left) {
    null => atOnce,
    final left when allowance!.single => left,
    final left => '$atOnce, $left',
  };
}

/// How many pages of a PDF may be chosen under [allowance], and how much of it
/// is left.
String describePickPages(AppLocalizations l10n, ExtractionAllowance allowance) {
  final atOnce = allowance.single
      ? l10n.pagesOne
      : l10n.pagesAtOnce(allowance.pdf?.pagesAtOnce ?? 1);
  final left = switch ((allowance.left, allowance.period)) {
    (null, _) => null,
    _ when allowance.single => _left(l10n, allowance),
    (final left?, LimitPeriod.month) => l10n.pagesLeftMonth(left),
    (final left?, LimitPeriod.day) => l10n.pagesLeftDay(left),
  };
  return [atOnce, ?left].join(', ');
}

/// That [allowance] is used up, and under it that a plan with more has more,
/// where one is [offered], or else when it can be used again after [now]: the
/// periods turn at midnight in Korea.
({String title, String? line}) describeUsedUp(
  AppLocalizations l10n,
  ExtractionAllowance allowance,
  DateTime now, {
  required bool offered,
}) {
  final daily = allowance.period == LimitPeriod.day;
  return (
    title: daily ? l10n.photosUsedUpDay : l10n.photosUsedUpMonth,
    line: offered
        ? l10n.photosMoreWithPlus
        : daily
        ? l10n.photosBackTomorrow
        : l10n.photosBackOn(nextMonth(now)),
  );
}

/// That the plan takes one photo, or one page of a PDF, at a time, and that one
/// that takes several does, where it is [offered].
({String title, String? line}) describeOneAtOnce(
  AppLocalizations l10n, {
  required bool pages,
  required bool offered,
}) => switch ((pages, offered)) {
  (false, true) => (title: l10n.photosOneFree, line: l10n.photosSeveralPlus),
  (false, false) => (title: l10n.photosOneOnly, line: null),
  (true, true) => (title: l10n.pagesOneFree, line: l10n.pagesSeveralPlus),
  (true, false) => (title: l10n.pagesOneOnly, line: null),
};

/// That the month's photos to read again are used up, and when there are more.
String describeRereadUsedUp(AppLocalizations l10n, DateTime now) =>
    '${l10n.rereadUsedUpMonth}\n${l10n.photosBackOn(nextMonth(now))}';

/// The first day of the month after the one [now] is in, in Korea.
DateTime nextMonth(DateTime now) {
  final korea = now.toUtc().add(const Duration(hours: 9));
  return DateTime(korea.year, korea.month + 1);
}
