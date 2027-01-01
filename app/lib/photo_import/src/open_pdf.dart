import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/app_button.dart';
import '../../design/app_sheet.dart';
import '../../l10n/app_localizations.dart';
import 'limit_dialog.dart';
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
/// all, unless the plan bought in [onLearnPlus] takes it. That offer is made
/// only for a file within [offeredMegabytes], what its plan takes. Null once the user picks none, or one over the size.
Future<OpenPdf?> pickPdf(
  BuildContext context,
  PhotoImports imports, {
  required Future<void> Function(BuildContext)? onLearnPlus,
  required Future<int?> Function() offeredMegabytes,
}) async {
  final l10n = AppLocalizations.of(context);
  PickedPdf? kept;
  while (true) {
    final allowance = imports.allowance;
    (String, String) said;
    try {
      final picked = kept ?? await imports.pdfs.pick();
      kept = null;
      if (picked == null) return null;
      final most = allowance?.pdf?.megabytes;
      if (most == null || picked.bytes <= most * _megabyte) {
        final pages = await picked.open();
        return OpenPdf(picked.name, pages);
      }
      var offer = allowance!.single ? onLearnPlus : null;
      final larger = offer == null ? null : await _within(offeredMegabytes());
      // Not offered for a file it is not known to take.
      if (larger == null || picked.bytes > larger * _megabyte) offer = null;
      if (context.mounted &&
          await showLimit(
            context,
            imports,
            _tooLarge(
              l10n,
              picked.bytes,
              offer == null ? math.max(most, larger ?? 0) : most,
              offered: offer != null,
            ),
            offer: offer,
          ) &&
          !(imports.allowance?.single ?? true)) {
        // The plan bought may take it.
        kept = picked;
        continue;
      }
      await picked.forget();
      return null;
    } on PdfRefused catch (refused) {
      said = switch (refused.refusal) {
        PdfRefusal.password => (l10n.pdfPassword, l10n.pdfPasswordBody),
        PdfRefusal.unreadable => (l10n.pdfUnreadable, l10n.pdfUnreadableBody),
      };
    }
    if (!context.mounted || !await _showRefused(context, said)) return null;
  }
}

const _megabyte = 1024 * 1024;

/// What [offered] resolves to, or null where that takes over 5 seconds.
Future<int?> _within(Future<int?> offered) async {
  try {
    return await offered.timeout(const Duration(seconds: 5));
  } on TimeoutException {
    return null;
  }
}

/// That a file of [bytes] is over [most] megabytes, its size rounded up so that
/// it is never said to be as large as is let through.
({String title, String? line}) _tooLarge(
  AppLocalizations l10n,
  int bytes,
  int most, {
  required bool offered,
}) {
  final size = (bytes / _megabyte).ceil();
  return (
    title: l10n.pdfTooLarge,
    line: offered
        ? l10n.pdfTooLargeFree(size, most)
        : l10n.pdfTooLargePlan(size, most),
  );
}

/// Says why a file cannot be opened; whether another is to be picked.
Future<bool> _showRefused(BuildContext context, (String, String) said) async =>
    await showAppSheet<bool>(
      context,
      builder: (context) {
        final (title, body) = said;
        return AppSheet(
          title: title,
          body: body,
          actions: [
            AppButton(
              label: AppLocalizations.of(context).pickAnotherFile,
              size: AppButtonSize.cta,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    ) ??
    false;
