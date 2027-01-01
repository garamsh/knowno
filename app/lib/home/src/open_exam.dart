import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/account.dart';
import '../../deck/deck.dart';
import '../../design/app_sheet.dart';
import '../../design/mascot_dialog.dart';
import '../../l10n/app_localizations.dart';
import '../../study/study.dart';
import 'above_menu.dart';
import 'exam_days.dart';
import 'exam_sheet.dart';

/// Opens exam mode above the menu: its sheet with the exam that is on, and
/// [adding], a note to choose as well. An account without 플러스 is told so
/// instead, with its way to 플러스 where the app sells it.
Future<void> openExam(
  BuildContext context,
  WidgetRef ref, {
  DeckId? adding,
}) async {
  final over = aboveMenu(context);
  if (ref.read(paidPlanProvider) == false) {
    final l10n = AppLocalizations.of(context);
    final offer = ref.read(purchaseOfferProvider);
    final learn = await showMascotDialog(
      over,
      title: l10n.examPlusTitle,
      line: l10n.examPlusLine,
      action: offer == null ? null : l10n.planLearnPlus,
    );
    if (learn && over.mounted) await offer!(over);
    return;
  }
  // The screen it is opened from has read all three.
  final exam = ref.read(examProvider).value;
  final decks = ref.read(decksProvider).value ?? const <Deck>[];
  final counts = ref.read(cardCountsProvider).value ?? const {};
  final controller = ref.read(examProvider.notifier);
  final today = examToday(ref);
  await showAppSheet<void>(
    over,
    builder: (context) => ExamSheet(
      notes: [
        for (final deck in decks)
          (id: deck.id, name: deck.name, cards: counts[deck.id] ?? 0),
      ],
      today: today,
      date: exam?.date,
      chosen: {...?exam?.deckIds, ?adding},
      on: exam != null,
      preview: controller.previewExam,
      onSave: controller.saveExam,
      onEnd: controller.endExam,
    ),
  );
}
