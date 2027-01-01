import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_sheet.dart';
import '../../design/app_text_field.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'exam_button.dart';
import 'study_time_steps.dart';

/// The most the sheet's title and buttons grow with the text size, and its
/// large time or the exam in its place: past it the time and − and + no longer stand on one screen
/// with "저장".
const studyTimeHeldScale = 1.3;
const _figureScale = 2.0;

/// The times picked at one press.
const _quick = [10, 30, 60, 120];

/// How long a held − or + waits before it goes on, and then between steps.
const _holdAfter = Duration(milliseconds: 450);
const _holdEvery = Duration(milliseconds: 130);

/// What a day of a picked time holds: its [cards], and whether those are all
/// the cards there are.
typedef StudyTimePreview = ({int cards, bool all});

/// The exam that sets the day: its date and how many notes it covers, the study
/// days until it, its cards a day, and whether time is short for every card,
/// which makes them the most suggested.
typedef StudyTimeExam = ({
  DateTime date,
  int notes,
  int daysLeft,
  int cards,
  bool short,
});

/// What the sheet asks of the screen that opened it as it closes.
enum StudyTimeNext { exam }

/// [minutes] in words: "1시간 30분".
String studyTimeWords(AppLocalizations l10n, int minutes) => [
  if (minutes >= 60) l10n.studyTimeHours(minutes ~/ 60),
  if (minutes % 60 != 0 || minutes == 0) l10n.studyTimeMinutes(minutes % 60),
].join(' ');

/// The sheet of the daily study time: the time, by − and +, the quick times or
/// typed, what a day of it holds, the way to set the day by an exam, and the
/// button that saves it; closing it keeps the time as it was. While an [exam]
/// sets the day it shows the exam instead, with the way to change it, and asks
/// before turning it off for a time.
class StudyTimeSheet extends StatefulWidget {
  const StudyTimeSheet({
    super.key,
    required this.minutes,
    required this.startedToday,
    required this.exam,
    required this.plus,
    required this.preview,
    required this.onSave,
    required this.onEndExam,
  });

  /// The time as saved.
  final int minutes;

  /// Whether the day already holds an answer, so a new time counts from
  /// tomorrow.
  final bool startedToday;

  final StudyTimeExam? exam;

  /// Whether the account has 플러스, without which the way to exam mode says so.
  final bool plus;

  final Future<StudyTimePreview> Function(int minutes) preview;
  final Future<void> Function(int minutes) onSave;
  final Future<void> Function() onEndExam;

  @override
  State<StudyTimeSheet> createState() => _StudyTimeSheetState();
}

class _StudyTimeSheetState extends State<StudyTimeSheet> {
  late var _minutes = widget.minutes;
  late var _exam = widget.exam;
  late Future<StudyTimePreview> _preview = _count(_minutes);
  var _asking = false;
  var _typing = false;
  var _saving = false;
  final _hours = TextEditingController();
  final _rest = TextEditingController();

  /// Why saving or turning the exam off failed; null while neither did.
  StudyFailure? _problem;

  @override
  void dispose() {
    _hours.dispose();
    _rest.dispose();
    super.dispose();
  }

  // Its failure is the builder's to say, which listens only once built.
  Future<StudyTimePreview> _count(int minutes) =>
      widget.preview(minutes)..ignore();

  void _pick(int minutes, {bool typing = false}) => setState(() {
    _minutes = minutes;
    _typing = typing;
    _preview = _count(minutes);
  });

  /// Whether − or + found a stop to go to.
  bool _step({required bool forward}) {
    final next = studyTimeStep(_minutes, forward: forward);
    if (next == null) return false;
    _pick(next);
    return true;
  }

  void _type() {
    _hours.text = '${_minutes ~/ 60}';
    _rest.text = '${_minutes % 60}';
    setState(() => _typing = true);
  }

  /// The time the fields hold, as the nearest that can be picked.
  int get _typed => nearestStudyTime(
    (int.tryParse(_hours.text) ?? 0) * 60 + (int.tryParse(_rest.text) ?? 0),
  );

  Future<void> _finish(Future<void> Function() write, VoidCallback done) async {
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await write();
    } on StudyFailure catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _problem = failure;
        });
      }
      return;
    }
    if (mounted) done();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final exam = _exam;
    final compact = MediaQuery.sizeOf(context).height <= AppSize.smallScreen;
    void close() => Navigator.of(context).pop();
    final problem = switch (_problem) {
      final failure? => _Problem(failure),
      null => null,
    };
    if (exam != null && _asking) {
      return AppSheet(
        title: l10n.studyTimeEndExamTitle,
        onClose: close,
        compact: compact,
        maxScale: studyTimeHeldScale,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s12,
          children: [
            StudyTimeLine(
              l10n.studyTimeEndExamLine(studyTimeWords(l10n, _minutes)),
            ),
            ?problem,
          ],
        ),
        actions: [
          AppButton(
            label: l10n.cancel,
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.cta,
            onPressed: () => setState(() {
              _asking = false;
              _problem = null;
            }),
          ),
          AppButton(
            label: l10n.studyTimeEndExam,
            size: AppButtonSize.cta,
            onPressed: _saving
                ? null
                : () => unawaited(
                    _finish(
                      widget.onEndExam,
                      () => setState(() {
                        _saving = false;
                        _asking = false;
                        _exam = null;
                      }),
                    ),
                  ),
          ),
        ],
      );
    }
    Widget examButton({required String line, int? day}) => ExamButton(
      title: l10n.examMode,
      line: line,
      badge: widget.plus ? null : l10n.planPlus,
      day: day,
      compact: compact,
      onTap: () => Navigator.of(context).pop(StudyTimeNext.exam),
    );
    return AppSheet(
      title: l10n.studyTimeTitle,
      onClose: close,
      compact: compact,
      maxScale: studyTimeHeldScale,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: compact ? AppSpace.s8 : AppSpace.s12,
        children: exam != null
            ? [
                // As large as the time it stands in for, so that no word of
                // it is cut.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: _figureScale,
                  child: _ExamCard(exam),
                ),
                examButton(
                  line: l10n.examRowOn(
                    DateFormat.MMMMd(l10n.localeName).format(exam.date),
                    exam.notes,
                  ),
                  day: exam.date.day,
                ),
                _Row(
                  label: l10n.studyTimeByTime,
                  onTap: () => setState(() => _asking = true),
                ),
              ]
            : [
                _TimeCard(
                  minutes: _minutes,
                  typing: _typing,
                  hours: _hours,
                  rest: _rest,
                  onType: _type,
                  onTyped: () => _pick(_typed, typing: true),
                  onTypingDone: () => _pick(_typed),
                  onStep: _step,
                  onQuick: _pick,
                  compact: compact,
                ),
                _Holds(preview: _preview, startedToday: widget.startedToday),
                examButton(line: l10n.examRowOff),
                ?problem,
              ],
      ),
      actions: [
        if (exam == null)
          AppButton(
            label: l10n.save,
            size: AppButtonSize.cta,
            onPressed: _saving
                ? null
                : () => unawaited(
                    _finish(
                      () => widget.onSave(_typing ? _typed : _minutes),
                      close,
                    ),
                  ),
          ),
      ],
    );
  }
}

/// The time, large, between − and +, over the quick times. At a large text
/// size − and + go under the time, and on a narrow screen the quick times take
/// two lines.
class _TimeCard extends StatelessWidget {
  const _TimeCard({
    required this.minutes,
    required this.typing,
    required this.hours,
    required this.rest,
    required this.onType,
    required this.onTyped,
    required this.onTypingDone,
    required this.onStep,
    required this.onQuick,
    required this.compact,
  });

  final int minutes;
  final bool typing;
  final TextEditingController hours;
  final TextEditingController rest;
  final VoidCallback onType;
  final VoidCallback onTyped;
  final VoidCallback onTypingDone;
  final bool Function({required bool forward}) onStep;
  final ValueChanged<int> onQuick;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    Widget step(AppGlyph glyph, String label, {required bool forward}) =>
        _StepButton(
          glyph: glyph,
          label: label,
          enabled: studyTimeStep(minutes, forward: forward) != null,
          onStep: () => onStep(forward: forward),
        );
    final less = step(AppGlyph.minus, l10n.studyTimeLess, forward: false);
    final more = step(AppGlyph.plus, l10n.studyTimeMore, forward: true);
    final time = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _figureScale,
      child: typing
          ? _Fields(
              hours: hours,
              rest: rest,
              onChanged: onTyped,
              onDone: onTypingDone,
            )
          : _Figure(minutes: minutes, onPressed: onType),
    );
    final quick = [
      for (final time in _quick)
        _QuickButton(
          label: studyTimeWords(l10n, time),
          selected: !typing && time == minutes,
          onPressed: () => onQuick(time),
        ),
    ];
    Widget line(List<Widget> buttons) => Row(
      spacing: AppSpace.s8,
      children: [for (final button in buttons) Expanded(child: button)],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? AppSpace.s12 : AppSpace.s16),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            spacing: compact ? AppSpace.s12 : AppSpace.s16,
            children: [
              if (scale < 1.3)
                Row(
                  spacing: AppSpace.s8,
                  children: [
                    SizedBox(width: AppSize.flatButton, child: less),
                    Expanded(child: Center(child: time)),
                    SizedBox(width: AppSize.flatButton, child: more),
                  ],
                )
              else ...[
                time,
                line([less, more]),
              ],
              if (constraints.maxWidth <
                  _quick.length * AppSize.flatButton * scale)
                Column(
                  spacing: AppSpace.s8,
                  children: [line(quick.sublist(0, 2)), line(quick.sublist(2))],
                )
              else
                line(quick),
            ],
          ),
        ),
      ),
    );
  }
}

/// [minutes] in large numbers with their units, pressed to type them.
class _Figure extends StatelessWidget {
  const _Figure({required this.minutes, required this.onPressed});

  final int minutes;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final number = AppType.heroWords.copyWith(color: colors.ink);
    final unit = AppType.headline.copyWith(color: colors.ink);
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    // A hair space parts a number from its unit.
    Widget part(int count, String words) => Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$count', style: number),
          TextSpan(text: '\u200a$words', style: unit),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: l10n.studyTimeType(studyTimeWords(l10n, minutes)),
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.field),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.flatButton),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: AppSpace.s8,
              children: [
                if (hours > 0) part(hours, l10n.studyTimeHourUnit),
                if (rest > 0 || hours == 0)
                  part(rest, l10n.studyTimeMinuteUnit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The hours and the minutes as fields, until the keyboard is done with them
/// or they lose the focus.
class _Fields extends StatelessWidget {
  const _Fields({
    required this.hours,
    required this.rest,
    required this.onChanged,
    required this.onDone,
  });

  final TextEditingController hours;
  final TextEditingController rest;
  final VoidCallback onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    Widget field(
      TextEditingController controller,
      String unit, {
      bool first = false,
    }) => Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSize.coverPreview),
              child: Semantics(
                label: unit,
                child: AppTextField(
                  controller: controller,
                  autofocus: first,
                  height: AppSize.bar,
                  style: AppType.figure,
                  inset: AppSpace.s4,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  textInputAction: first
                      ? TextInputAction.next
                      : TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  onChanged: (_) => onChanged(),
                  onSubmitted: first ? null : (_) => onDone(),
                ),
              ),
            ),
          ),
          ExcludeSemantics(
            child: Text(
              unit,
              style: AppType.headline.copyWith(color: colors.ink),
            ),
          ),
        ],
      ),
    );
    return Focus(
      skipTraversal: true,
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (!focused) onDone();
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSpace.s8,
        children: [
          field(hours, l10n.studyTimeHourUnit, first: true),
          field(rest, l10n.studyTimeMinuteUnit),
        ],
      ),
    );
  }
}

/// − or +: steps once at a press, and on and on while held, as long as [onStep]
/// finds somewhere to go.
class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.glyph,
    required this.label,
    required this.enabled,
    required this.onStep,
  });

  final AppGlyph glyph;
  final String label;
  final bool enabled;
  final bool Function() onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _timer;

  void _release() {
    _timer?.cancel();
    _timer = null;
  }

  void _hold() {
    if (!widget.onStep()) return _release();
    _timer = Timer(_holdEvery, _hold);
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.enabled;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: enabled ? () => widget.onStep() : null,
      child: Material(
        color: enabled
            ? colors.brandTint
            : colors.brandTint.withValues(alpha: AppFade.held),
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: GestureDetector(
          onLongPressStart: enabled
              ? (_) => _timer = Timer(_holdAfter - kLongPressTimeout, _hold)
              : null,
          onLongPressEnd: (_) => _release(),
          onLongPressCancel: _release,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.field),
            onTap: enabled ? () => widget.onStep() : null,
            child: SizedBox(
              height: AppSize.flatButton,
              child: Center(
                child: AppIcon(
                  widget.glyph,
                  color: enabled ? colors.accent : colors.outline,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the quick times, filled while it is the time shown.
class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.field);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.primary : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.primary : colors.brandTint,
            width: AppSize.planLineChosen,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.bar),
            child: Center(
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: AppType.bodyStrong.copyWith(
                    color: selected ? colors.onPrimary : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a day of the shown time holds, said anew as it changes, and since when
/// a new time counts.
class _Holds extends StatelessWidget {
  const _Holds({required this.preview, required this.startedToday});

  final Future<StudyTimePreview> preview;
  final bool startedToday;

  Widget _count(String line, AppColors colors) => Text(
    keepWords(line),
    semanticsLabel: line,
    textAlign: TextAlign.center,
    style: AppType.back.copyWith(
      color: colors.ink,
      fontWeight: FontWeight.w800,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Column(
      spacing: AppSpace.s4,
      children: [
        FutureBuilder(
          future: preview,
          builder: (context, read) => switch ((read.data, read.error)) {
            (_, final StudyFailure failure) => _Problem(failure),
            (_, final error?) => Error.throwWithStackTrace(
              error,
              read.stackTrace ?? StackTrace.empty,
            ),
            (final holds, _) => Semantics(
              liveRegion: true,
              child: _count(
                // The line keeps its place while the first count is read.
                switch (holds) {
                  null => ' ',
                  (:final cards, all: true) => l10n.studyTimeAllCards(cards),
                  (:final cards, all: false) => l10n.studyTimeCards(cards),
                },
                colors,
              ),
            ),
          },
        ),
        if (startedToday)
          Text(
            keepWords(l10n.studyTimeTomorrow),
            semanticsLabel: l10n.studyTimeTomorrow,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: colors.muted),
          ),
      ],
    );
  }
}

/// The exam that sets the day, in the time's place.
class _ExamCard extends StatelessWidget {
  const _ExamCard(this.exam);

  final StudyTimeExam exam;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final left = exam.daysLeft > 0
        ? l10n.examDaysLeft(exam.daysLeft)
        : l10n.examToday;
    // The exam's day has no days to average over.
    final cards = exam.daysLeft == 0
        ? l10n.studyTimeExamDayCards(exam.cards)
        : exam.short
        ? l10n.studyTimeExamShortCards(exam.cards)
        : l10n.studyTimeExamCards(exam.cards);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.row),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s28,
        ),
        child: Column(
          spacing: AppSpace.s4,
          children: [
            Text(
              keepWords(left),
              semanticsLabel: left,
              textAlign: TextAlign.center,
              style: AppType.title.copyWith(color: colors.ink),
            ),
            Text(
              keepWords(cards),
              semanticsLabel: cards,
              textAlign: TextAlign.center,
              style: AppType.body.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of its own that leads somewhere.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.row);
    return Semantics(
      button: true,
      child: Material(
        color: colors.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.flatButton),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s8,
              ),
              child: Row(
                spacing: AppSpace.s12,
                children: [
                  Expanded(
                    child: Text(
                      keepWords(label),
                      semanticsLabel: label,
                      style: AppType.body.copyWith(color: colors.ink),
                    ),
                  ),
                  AppIcon(
                    AppGlyph.chevronRight,
                    size: AppSize.smallIcon,
                    color: colors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The line under a question's title, in the size of running text.
class StudyTimeLine extends StatelessWidget {
  const StudyTimeLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    keepWords(text),
    semanticsLabel: text,
    style: AppType.body.copyWith(color: AppColors.of(context).muted),
  );
}

/// Why a count or a write failed.
class _Problem extends StatelessWidget {
  const _Problem(this.failure);

  final StudyFailure failure;

  @override
  Widget build(BuildContext context) {
    final message = describeStudyFailure(AppLocalizations.of(context), failure);
    return Semantics(
      liveRegion: true,
      child: Text(
        keepWords(message),
        semanticsLabel: message,
        textAlign: TextAlign.center,
        style: AppType.body.copyWith(color: AppColors.of(context).dontKnowText),
      ),
    );
  }
}
