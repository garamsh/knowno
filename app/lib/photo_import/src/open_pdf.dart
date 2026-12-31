import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../l10n/app_localizations.dart';
import 'extraction_client.dart';
import 'page_pictures.dart';
import 'pdf_source.dart';
import 'photo_imports.dart';

/// A PDF open for its pages to be chosen, whose screen closes it.
final class OpenPdf {
  OpenPdf(this.name, this.pages) : pictures = PagePictures(pages);

  final String name;
  final PdfPages pages;
  final PagePictures pictures;

  Future<void> close() {
    pictures.dispose();
    return pages.close();
  }
}

/// Lets the user pick a PDF and opens it, saying over [context] why one cannot
/// be opened and offering another; one over the plan's size is not opened at
/// all, unless the plan bought in [onLearnPlus], the offer of one that takes
/// larger ones, takes it. Null once the user picks none, or closes that offer
/// with the plan as it was.
Future<OpenPdf?> pickPdf(
  BuildContext context,
  PhotoImports imports, {
  required Future<void> Function(BuildContext)? onLearnPlus,
}) async {
  final l10n = AppLocalizations.of(context);
  PickedPdf? kept;
  while (true) {
    final allowance = imports.allowance;
    (String, String) said;
    // The file too large for the plan, kept while a plan that takes it is
    // offered.
    PickedPdf? large;
    try {
      final picked = kept ?? await imports.pdfs.pick();
      kept = null;
      if (picked == null) return null;
      final most = allowance?.pdf?.megabytes;
      if (most == null || picked.bytes <= most * _megabyte) {
        final pages = await picked.open();
        return OpenPdf(picked.name, pages);
      }
      said = _tooLarge(l10n, picked.bytes, most, allowance!);
      if (allowance.single && onLearnPlus != null) {
        large = picked;
      } else {
        await picked.forget();
      }
    } on PdfRefused catch (refused) {
      said = switch (refused.refusal) {
        PdfRefusal.password => (l10n.pdfPassword, l10n.pdfPasswordBody),
        PdfRefusal.unreadable => (l10n.pdfUnreadable, l10n.pdfUnreadableBody),
      };
    }
    final next = context.mounted
        ? await _showRefused(context, said, offersPlus: large != null)
        : null;
    if (next == _Next.plus && context.mounted) {
      await onLearnPlus!(context);
      await imports.readLeft();
      final most = imports.allowance?.pdf?.megabytes;
      if (context.mounted &&
          (most == null || large!.bytes <= most * _megabyte)) {
        kept = large;
        continue;
      }
    }
    await large?.forget();
    if (next != _Next.another || !context.mounted) return null;
  }
}

const _megabyte = 1024 * 1024;

/// That a file of [bytes] is over [most] megabytes, its size rounded up so that
/// it is never said to be as large as is let through.
(String, String) _tooLarge(
  AppLocalizations l10n,
  int bytes,
  int most,
  ExtractionAllowance allowance,
) {
  final size = (bytes / _megabyte).ceil();
  return (
    l10n.pdfTooLarge,
    allowance.single
        ? l10n.pdfTooLargeFree(size, most)
        : l10n.pdfTooLargePlan(size, most),
  );
}

enum _Next { another, plus }

Future<_Next?> _showRefused(
  BuildContext context,
  (String, String) said, {
  required bool offersPlus,
}) => showAppSheet<_Next>(
  context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final (title, body) = said;
    return AppSheet(
      title: title,
      body: body,
      actions: [
        AppButton(
          label: l10n.pickAnotherFile,
          size: AppButtonSize.cta,
          onPressed: () => Navigator.of(context).pop(_Next.another),
        ),
        if (offersPlus)
          AppButton(
            label: l10n.planLearnPlus,
            variant: AppButtonVariant.flat,
            onPressed: () => Navigator.of(context).pop(_Next.plus),
          ),
      ],
    );
  },
);
