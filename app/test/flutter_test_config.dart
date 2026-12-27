import 'dart:async';

import 'package:knowno/deck/deck.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/mascot.dart';
import 'package:knowno/home/src/home_scene.dart';
import 'package:knowno/study/study.dart';

/// Loads the engine library once before every test file, as the composition
/// site does before `runApp`: a study session places its cards through the
/// engine's today's list, a synchronous call.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await Scheduler.load();
  installMarkupEngine(const BridgeMarkupEngine());
  mascotsMove = false;
  iconsTurn = false;
  homeSceneMoves = false;
  await testMain();
}
