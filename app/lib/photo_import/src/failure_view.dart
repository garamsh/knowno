import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../design/app_button.dart';
import '../../design/theme.dart';
import '../../design/word_break.dart';
import '../../l10n/app_localizations.dart';
import 'failure.dart';
import 'failure_message.dart';
import 'photo_strip.dart';

/// What the user can do about a failure, in the words of its button.
typedef FailureAction = ({String label, VoidCallback onTap});

/// No card came of the photos: why, the photo where there is one, and up to two
/// [actions], the first the screen's one raised button.
class FailureView extends StatelessWidget {
  const FailureView({
    super.key,
    required this.failure,
    this.pdf = false,
    required this.image,
    required this.onOpenPhoto,
    required this.actions,
  });

  final PhotoImportFailure failure;

  /// Whether it is of pages of a PDF.
  final bool pdf;

  /// The photo that was not read; null where the failure came instead of one.
  final ImageProvider? image;
  final VoidCallback onOpenPhoto;
  final List<FailureAction> actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (title, body) = describeNoCards(l10n, failure, pdf: pdf);
    final image = this.image;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.close,
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.gutter,
                AppSpace.s4,
                AppSpace.gutter,
                AppSpace.s12,
              ),
              sliver: SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        keepWords(title),
                        semanticsLabel: title,
                        style: AppType.title.copyWith(color: colors.ink),
                      ),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        keepWords(body),
                        semanticsLabel: body,
                        style: AppType.note.copyWith(color: colors.muted),
                      ),
                    ),
                    if (image != null) ...[
                      const SizedBox(height: AppSpace.s20),
                      Expanded(
                        child: LargePhoto(
                          image: image,
                          label: pdf ? l10n.sourcePdf : null,
                          onTap: onOpenPhoto,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: actions.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.gutter,
                  AppSpace.s8,
                  AppSpace.gutter,
                  AppSpace.s16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.s16,
                  children: [
                    for (final (i, (:label, :onTap)) in actions.indexed)
                      i == 0
                          ? AppButton(
                              label: label,
                              size: AppButtonSize.cta,
                              onPressed: onTap,
                            )
                          : AppButton(
                              label: label,
                              variant: AppButtonVariant.flat,
                              onPressed: onTap,
                            ),
                  ],
                ),
              ),
            ),
    );
  }
}
