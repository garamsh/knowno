import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/database/database.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/media/media.dart';
import 'package:knowno/study/study.dart';
import 'package:uuid/uuid.dart';

import '../media/fakes.dart';

void main() {
  /// A container over [study] on [clock], for an account the server says is
  /// [paid] or not.
  ProviderContainer containerOf(
    StudyRepository study,
    DateTime clock, {
    required bool paid,
  }) {
    final container = ProviderContainer(
      overrides: [
        studyRepositoryProvider.overrideWithValue(study),
        studyClockProvider.overrideWithValue(() => clock),
        studyZoneProvider.overrideWithValue((_) => const Duration(hours: 9)),
        paidPlanProvider.overrideWithValue(paid),
      ],
    );
    addTearDown(container.dispose);
    container.listen(examProvider, (_, _) {});
    return container;
  }

  test('an exam is on while its day has not passed, a note of it is left, '
      'the plan is paid and the mode is open', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var ids = 0;
    final study = StudyRepository(db, newId: () => '${ids++}');
    final decks = DeckRepository(
      db,
      clock: () => DateTime.utc(2027, 1, 20),
      newId: const Uuid().v4,
      media: MediaStore(
        db,
        FakeMediaServer(),
        directory: newMediaDirectory(),
        clock: () => DateTime.utc(2027, 1, 20),
        newId: const Uuid().v4,
      ),
    );
    final deck = (await decks.createDeck('deck')).id;
    final date = DateTime.utc(2027, 3, 1);

    final open = containerOf(study, DateTime.utc(2027, 1, 20), paid: true);
    expect(await open.read(examProvider.future), isNull);
    await open.read(examProvider.notifier).saveExam(date, {deck});
    await pumpEventQueue();
    expect(open.read(examProvider).value?.date, date);
    expect(open.read(examProvider).value?.deckIds, {deck});
    final plan = await open.read(examProvider.notifier).previewExam(date, {
      deck,
    });
    expect((plan.daysLeft, plan.total), (40, 0));

    final closed = containerOf(study, DateTime.utc(2027, 1, 3, 9), paid: true);
    expect(closed.read(examOpenProvider), isFalse);
    expect(await closed.read(examProvider.future), isNull);

    final free = containerOf(study, DateTime.utc(2027, 1, 20), paid: false);
    expect(await free.read(examProvider.future), isNull);

    final after = containerOf(study, DateTime.utc(2027, 3, 3), paid: true);
    expect(await after.read(examProvider.future), isNull);

    await decks.deleteDeck(deck);
    await pumpEventQueue();
    expect(open.read(examProvider).value, isNull);
  });
}
