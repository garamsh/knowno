import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:knowno/account/account.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/study.dart';

/// Exam mode without its counts and writes: [exam] on, [plan] for any notes,
/// and every write kept.
class FakeExam extends ExamController {
  FakeExam({this.exam, this.plan = fittingPlan});

  final Exam? exam;
  final ExamPlan plan;
  final saved = <Exam>[];
  var ended = 0;
  final previewed = <Exam>[];

  @override
  Stream<Exam?> build() => Stream.value(exam);

  @override
  Future<void> saveExam(DateTime date, Set<DeckId> deckIds) async =>
      saved.add((date: date, deckIds: deckIds));

  @override
  Future<void> endExam() async => ended++;

  @override
  Future<ExamPlan> previewExam(DateTime date, Set<DeckId> deckIds) async {
    previewed.add((date: date, deckIds: deckIds));
    return plan;
  }
}

const fittingPlan = ExamPlan(
  daysLeft: 30,
  perDay: 44,
  minutes: 9,
  covers: 388,
  total: 388,
  perDayForAll: 44,
  shortOfTime: false,
);

const shortPlan = ExamPlan(
  daysLeft: 7,
  perDay: 80,
  minutes: 20,
  covers: 280,
  total: 656,
  perDayForAll: 170,
  shortOfTime: true,
);

/// [exam] as the screens read it, on an account with 플러스 unless [locked].
List<Override> examOverrides(
  FakeExam exam, {
  bool open = true,
  bool locked = false,
}) => [
  examOpenProvider.overrideWithValue(open),
  examProvider.overrideWith(() => exam),
  planLockedProvider.overrideWithValue(locked),
];
