import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../deck/deck.dart';
import '../../design/app_button.dart';
import '../../design/app_icon.dart';
import '../../design/app_list_row.dart';
import '../../design/app_section_label.dart';
import '../../design/app_sheet.dart';
import '../../design/round_check.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'exam_dates.dart';
import 'exam_days.dart';

/// A note the exam sheet offers.
typedef ExamNote = ({DeckId id, String name, int cards});

/// The sheet of exam mode: the exam's date, the notes on it, what that asks of
/// a day, and the button that turns it on, or, while it is [on], saves it over
/// one that turns it off. With no date it asks for one first, and shows only
/// the calendar while it does.
class ExamSheet extends StatefulWidget {
  const ExamSheet({
    super.key,
    required this.notes,
    required this.today,
    required this.date,
    required this.chosen,
    required this.on,
    required this.preview,
    required this.onSave,
    required this.onEnd,
  });

  final List<ExamNote> notes;

  /// The study day it is, at UTC midnight.
  final DateTime today;

  /// The date and the notes it opens with.
  final DateTime? date;
  final Set<DeckId> chosen;

  final bool on;
  final Future<ExamPlan> Function(DateTime date, Set<DeckId> decks) preview;
  final Future<void> Function(DateTime date, Set<DeckId> decks) onSave;
  final Future<void> Function() onEnd;

  @override
  State<ExamSheet> createState() => _ExamSheetState();
}

class _ExamSheetState extends State<ExamSheet> {
  /// Null until one that can still be saved is picked.
  late var _date = widget.date?.isAfter(widget.today) ?? false
      ? widget.date
      : null;
  late var _picking = _date == null;
  late final _chosen = {
    for (final note in widget.notes)
      if (widget.chosen.contains(note.id)) note.id,
  };
  Future<ExamPlan>? _plan;
  var _saving = false;

  /// Why turning it on, saving it or turning it off failed; null while none
  /// did.
  StudyFailure? _problem;

  @override
  void initState() {
    super.initState();
    _count();
  }

  bool get _hasCards =>
      widget.notes.any((note) => note.cards > 0 && _chosen.contains(note.id));

  /// Counts the plan again, for the date and notes now chosen.
  void _count() {
    final date = _date;
    _plan = date == null || !_hasCards
        ? null
        // Its failure is the builder's to say, which listens only once built.
        : (widget.preview(date, {..._chosen})..ignore());
  }

  Future<void> _finish(Future<void> Function() write) async {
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
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = _date;
    final plan = _picking || _plan == null
        ? null
        : FutureBuilder<ExamPlan>(
            future: _plan,
            builder: (context, read) => switch ((read.data, read.error)) {
              (final data?, _) => _PlanWords(data),
              (_, final StudyFailure failure) => _Problem(failure),
              (_, final error?) => Error.throwWithStackTrace(
                error,
                read.stackTrace ?? StackTrace.empty,
              ),
              _ => const SizedBox.shrink(),
            },
          );
    // It stays over the button, however many the notes, until the text is so
    // large that the two would leave them no room.
    final pinned = MediaQuery.textScalerOf(context).scale(1) < 1.5;
    return AppSheet(
      title: l10n.examMode,
      onClose: () => Navigator.of(context).pop(),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionLabel(l10n.examDate),
          if (_picking)
            ExamDates(
              first: widget.today.add(const Duration(days: 1)),
              last: DateTime.utc(
                widget.today.year + 2,
                widget.today.month,
                widget.today.day,
              ),
              selected: date,
              onPicked: (picked) => setState(() {
                _date = picked;
                _picking = false;
                _count();
              }),
            )
          else ...[
            _DateRow(
              date: date!,
              daysLeft: examDaysLeft(date, widget.today),
              onTap: () => setState(() => _picking = true),
            ),
            const SizedBox(height: AppSpace.s24),
            AppSectionLabel(l10n.examNotes),
            AppGroup(
              children: [for (final note in widget.notes) _noteRow(note)],
            ),
            if (plan != null && !pinned)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s16),
                child: plan,
              ),
          ],
        ],
      ),
      actions: [
        if (!_picking) ...[
          if (plan != null && pinned)
            // With the actions' own gap, the space the pictures leave.
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: plan,
            ),
          if (_problem case final failure?) _Problem(failure),
          AppButton(
            label: widget.on ? l10n.save : l10n.examTurnOn,
            size: AppButtonSize.cta,
            onPressed: _hasCards && !_saving
                ? () => unawaited(
                    _finish(() => widget.onSave(_date!, {..._chosen})),
                  )
                : null,
          ),
          if (widget.on)
            AppButton(
              label: l10n.examTurnOff,
              variant: AppButtonVariant.text,
              size: AppButtonSize.cta,
              onPressed: _saving
                  ? null
                  : () => unawaited(_finish(widget.onEnd)),
            ),
        ],
      ],
    );
  }

  Widget _noteRow(ExamNote note) {
    final chosen = _chosen.contains(note.id);
    return AppListRow(
      title: note.name,
      selected: chosen,
      onTap: () => setState(() {
        chosen ? _chosen.remove(note.id) : _chosen.add(note.id);
        _count();
      }),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpace.s12,
        children: [
          Text(
            AppLocalizations.of(context).deckRowCards(note.cards),
            style: AppType.caption.copyWith(color: AppColors.of(context).muted),
          ),
          RoundCheck(on: chosen),
        ],
      ),
    );
  }
}

/// The picked date and the days left to it, which opens the calendar again.
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.date,
    required this.daysLeft,
    required this.onTap,
  });

  final DateTime date;
  final int daysLeft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppRadius.row);
    final day = DateFormat.MMMMEEEEd(l10n.localeName).format(date);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: colors.surface,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              // The days left move under the date where both do not fit.
              child: Row(
                spacing: AppSpace.s8,
                children: [
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpace.s8,
                      children: [
                        Text(
                          keepWords(day),
                          semanticsLabel: day,
                          style: AppType.body,
                        ),
                        Text(
                          l10n.examRemaining(daysLeft),
                          style: AppType.body.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  AppIcon(AppGlyph.chevronDown, color: colors.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What [plan] asks of a day, under the notes; short of time, what can be seen
/// and what seeing all of it would take.
/// Why a read or a write of the exam failed.
class _Problem extends StatelessWidget {
  const _Problem(this.failure);

  final StudyFailure failure;

  @override
  Widget build(BuildContext context) {
    final text = describeStudyFailure(AppLocalizations.of(context), failure);
    return Semantics(
      liveRegion: true,
      child: Text(
        keepWords(text),
        semanticsLabel: text,
        textAlign: TextAlign.center,
        style: AppType.caption.copyWith(
          color: AppColors.of(context).dontKnowText,
        ),
      ),
    );
  }
}

class _PlanWords extends StatelessWidget {
  const _PlanWords(this.plan);

  final ExamPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final quiet = AppType.secondary.copyWith(color: colors.muted);
    Widget words(String text, TextStyle style) => Text(
      keepWords(text),
      semanticsLabel: text,
      textAlign: TextAlign.center,
      style: style,
    );
    return Semantics(
      liveRegion: true,
      child: Column(
        spacing: AppSpace.s4,
        children: plan.shortOfTime
            ? [
                words(l10n.examShortPerDay(plan.perDay), AppType.headline),
                words(l10n.examShortCovers(plan.total, plan.covers), quiet),
                words(
                  l10n.examShortForAll(plan.perDayForAll),
                  AppType.caption.copyWith(color: colors.muted),
                ),
              ]
            : [
                words(
                  l10n.examPerDay(plan.perDay, plan.minutes),
                  AppType.headline,
                ),
                words(l10n.examSpread, quiet),
              ],
      ),
    );
  }
}
