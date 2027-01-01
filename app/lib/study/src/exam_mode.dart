import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../deck/deck.dart' show DeckId;
import 'exam_goal.dart';

/// The exam that is on: its day, a UTC midnight holding the date alone, and its
/// notes, those deleted since left out.
typedef Exam = ({DateTime date, Set<DeckId> deckIds});

/// Whether exam mode is open to the account: where it is not, nothing of it
/// shows.
final examOpenProvider = Provider<bool>((ref) => false);

/// The exam that is on, or null, and its writes.
final examProvider = StreamNotifierProvider<ExamController, Exam?>(
  ExamController.new,
);

class ExamController extends StreamNotifier<Exam?> {
  @override
  Stream<Exam?> build() => Stream.value(null);

  /// Turns exam mode on, or changes it: [date] and the notes [deckIds].
  Future<void> saveExam(DateTime date, Set<DeckId> deckIds) =>
      throw UnimplementedError();

  /// Turns exam mode off.
  Future<void> endExam() => throw UnimplementedError();

  /// The plan an exam on [date] over [deckIds] would have, were it saved today.
  Future<ExamPlan> previewExam(DateTime date, Set<DeckId> deckIds) =>
      throw UnimplementedError();
}
