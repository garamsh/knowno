import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'allowance_words.dart';
import 'import_job.dart';
import 'source_words.dart';

/// "다시 읽기" under a photo full screen, which closes it and reads [photo]
/// again, over what that does; faint, over why, once the month's are used up;
/// that the photo was read again, once it was; nothing where it cannot be read
/// again for any other reason.
class RereadFooter extends StatelessWidget {
  const RereadFooter({
    super.key,
    required this.job,
    required this.photo,
    required this.words,
    required this.now,
  });

  final ImportJob job;
  final JobPhoto photo;

  /// What the job's photos are called.
  final SourceWords words;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: job,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final can = job.canReread(photo);
      final already = job.rereadAlready(photo);
      if (!can && !already && !job.rereadsUsedUp(photo)) {
        return const SizedBox.shrink();
      }
      final said = can
          ? words.rereadBody
          : already
          ? words.rereadAlready
          : describeRereadUsedUp(l10n, now());
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.gutter,
            0,
            AppSpace.gutter,
            AppSpace.s16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.s16,
            children: [
              Text(
                keepWords(said),
                semanticsLabel: said,
                textAlign: TextAlign.center,
                style: AppType.note.copyWith(
                  color: AppColors.of(context).muted,
                ),
              ),
              if (!already)
                AppButton(
                  label: l10n.reread,
                  variant: AppButtonVariant.flat,
                  onPressed: !can || job.changing || job.reading
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          job.rereadPhoto(photo);
                        },
                ),
            ],
          ),
        ),
      );
    },
  );
}
