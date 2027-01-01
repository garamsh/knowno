import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/mascot.dart';

import '../assistant/fakes.dart';
import '../word_breaks.dart';
import 'assistant_home.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'the app offers no chat: 홈 keeps the mascot, which is no button, and shows no bubble',
    (tester) async {
      final home = await openHome(
        tester,
        client: FakeAssistantClient(),
        offered: null,
        stored: storedChatWithProposal(),
        semantics: true,
      );
      expect(shownText('Create a note'), findsOneWidget);
      expect(shownText('Make your first note with Malangi'), findsNothing);
      expect(find.byType(Mascot), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Chat with Malangi')), findsNothing);
      expect(shownText('3 cards ready'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(shownText("Let's talk with Malangi"), findsNothing);
      await home.close();
    },
  );

  testWidgets('설정 opens the conversation the device keeps', (tester) async {
    final home = await openHome(
      tester,
      client: FakeAssistantClient(),
      offered: null,
      stored: storedChatWithProposal(),
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(shownText('Study'));
    await tester.pumpAndSettle();
    await tester.tap(shownText('Past chat with Mallang'));
    await tester.pumpAndSettle();
    expect(shownText('만들었어요'), findsOneWidget);
    expect(shownText('Add 3 cards'), findsOneWidget);
    await home.close();
  });

  testWidgets('설정 says nothing of it where the device keeps none', (
    tester,
  ) async {
    final home = await openHome(
      tester,
      client: FakeAssistantClient(),
      offered: null,
      stored: {'assistant.draft': 'half a message'},
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(shownText('Study'));
    await tester.pumpAndSettle();
    // 학습's other rows are there, and nothing of a conversation.
    expect(shownText('Labels'), findsOneWidget);
    expect(shownText('Past chat with Mallang'), findsNothing);
    await home.close();
  });
}
