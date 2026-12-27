import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_notice.dart';
import 'package:knowno/design/theme.dart';

import '../word_breaks.dart';

void main() {
  testWidgets('a notice at text scale 3.12 breaks only between words and is '
      'read as written', (tester) async {
    const message = '신고했어요. 검토할게요.';
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 3.12;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );

    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .showSnackBar(AppNotice(message));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    expectBreaksBetweenWords(tester, message);
    expect(find.bySemanticsLabel(message), findsOneWidget);
    semantics.dispose();
  });
}
