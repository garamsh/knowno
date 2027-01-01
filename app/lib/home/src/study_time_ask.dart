import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart';
import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'study_time_sheet.dart';

/// Asks once, over [child], for the longer or shorter daily time [time] has to
/// ask about: once for each way, for an account, on this device. It waits
/// while another tab is selected or anything is open over [child], so it is
/// never in study's way.
class StudyTimeAsking extends ConsumerStatefulWidget {
  const StudyTimeAsking({super.key, required this.time, required this.child});

  final DayTime? time;
  final Widget child;

  @override
  ConsumerState<StudyTimeAsking> createState() => _StudyTimeAskingState();
}

class _StudyTimeAskingState extends ConsumerState<StudyTimeAsking> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(StudyTimeAsking old) {
    super.didUpdateWidget(old);
    _look();
  }

  bool get _seen =>
      Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);

  /// Opens the ask after this frame, where there is one to make and 홈 is seen.
  void _look() {
    // Both are read here, so that a change in either looks again.
    if (!_seen || widget.time?.ask == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  void _ask() {
    final time = widget.time;
    final ask = time?.ask;
    if (!mounted || time == null || ask == null || !_seen) return;
    final storage = ref.read(studyStorageProvider);
    final owner = switch (ref.read(accountStateProvider)) {
      SignedIn(:final userId) => userId.value,
      _ => '',
    };
    if (timeAsked(storage, owner, up: ask.up)) return;
    // Shown is asked, however it is closed.
    unawaited(keepTimeAsked(storage, owner, up: ask.up));
    final repository = ref.read(studyRepositoryProvider);
    final clock = ref.read(studyClockProvider);
    unawaited(
      showAppSheet<void>(
        aboveMenu(context),
        builder: (context) => StudyTimeAskSheet(
          up: ask.up,
          from: time.chosen,
          to: ask.minutes,
          cards: timePreviewOf(ask.minutes, time.basis).cards,
          onTake: () =>
              repository.saveStudyTimeChoice(ask.minutes, at: clock()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "하루 20분으로 늘려 볼까요?", or shorter: the time [to] and what a day of
/// it holds, over the button taking it and the one keeping [from].
class StudyTimeAskSheet extends StatefulWidget {
  const StudyTimeAskSheet({
    super.key,
    required this.up,
    required this.from,
    required this.to,
    required this.cards,
    required this.onTake,
  });

  final bool up;
  final int from;
  final int to;
  final int cards;
  final Future<void> Function() onTake;

  @override
  State<StudyTimeAskSheet> createState() => _StudyTimeAskSheetState();
}

class _StudyTimeAskSheetState extends State<StudyTimeAskSheet> {
  var _saving = false;
  StudyFailure? _problem;

  Future<void> _take() async {
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await widget.onTake();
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
    final to = studyTimeWords(l10n, widget.to);
    final problem = switch (_problem) {
      final failure? => describeStudyFailure(l10n, failure),
      null => null,
    };
    return AppSheet(
      title: widget.up ? l10n.studyTimeAskUp(to) : l10n.studyTimeAskDown(to),
      onClose: () => Navigator.of(context).pop(),
      compact: MediaQuery.sizeOf(context).height <= AppSize.smallScreen,
      maxScale: studyTimeHeldScale,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.s12,
        children: [
          StudyTimeLine(l10n.studyTimeAskLine(widget.cards)),
          if (problem != null)
            Semantics(
              liveRegion: true,
              child: Text(
                keepWords(problem),
                semanticsLabel: problem,
                textAlign: TextAlign.center,
                style: AppType.body.copyWith(
                  color: AppColors.of(context).dontKnowText,
                ),
              ),
            ),
        ],
      ),
      actions: [
        AppButton(
          label: l10n.studyTimeChange(to),
          size: AppButtonSize.cta,
          onPressed: _saving ? null : () => unawaited(_take()),
        ),
        AppButton(
          label: l10n.studyTimeKeep(studyTimeWords(l10n, widget.from)),
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
