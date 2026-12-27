import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/assistant/src/assistant_client.dart';
import 'package:knowno/assistant/src/assistant_controller.dart';
import 'package:knowno/assistant/src/conversation.dart';
import 'package:knowno/assistant/src/protocol.dart';
import 'package:knowno/assistant/src/providers.dart';

import '../word_breaks.dart';
import 'fakes.dart';

ShownProposal _shown(String id, String name, {Added? added}) =>
    ShownProposal.of(
      proposalOf(
        id: id,
        name: name,
        groups: [
          ('$name group', CardForm.text, [('$name 1', 'a'), ('$name 2', 'b')]),
        ],
      ),
    ).copyWith(added: added);

/// A conversation kept from while the chat was offered: a proposal added, one
/// shown and then shown again, a job still reading, and a question under a
/// reply that failed.
final _kept = {
  'assistant.draft': 'half a message',
  'assistant.conversation': Conversation(
    turns: [
      const UserTurn(id: 'u0', text: 'make some'),
      AssistantTurn(
        id: 'a0',
        text: 'made two',
        proposals: [
          _shown(
            'done',
            'Done',
            added: const Added(deckId: 'd0', deckName: 'Done', count: 2),
          ),
          _shown('again', 'Again'),
        ],
        ending: Ending.ok,
      ),
      AssistantTurn(
        id: 'a1',
        text: 'made it again',
        proposals: [_shown('again', 'Again')],
        ending: Ending.ok,
      ),
      AssistantTurn(
        id: 'a2',
        text: 'one more',
        proposals: [_shown('more', 'More')],
        job: const JobProgress(id: 'j', photos: 3),
        ending: Ending.ok,
      ),
      const AssistantTurn(
        id: 'a3',
        text: 'which form?',
        choice: Choice(prompt: 'Form', options: ['Table']),
        ending: Ending.modelError,
      ),
    ],
  ).encode(),
};

void main() {
  /// Scrolls the turns until [finder] is drawn.
  Future<void> reach(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows what was said and offers nothing that sends a message', (
    tester,
  ) async {
    final client = FakeAssistantClient()
      ..polls.add(
        const JobPolled(
          JobProgress(id: 'j', photos: 3, finished: 3, state: JobState.done),
        ),
      );
    await pumpChat(
      tester,
      client,
      await openAssistantStorage(tester, _kept),
      offered: false,
    );
    expect(shownText('Past chat'), findsOneWidget);
    expect(shownText('which form?'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.textContaining('left today'), findsNothing);
    // Neither the question's answer, the failed reply's retry nor a remake.
    expect(shownText('Form'), findsOneWidget);
    expect(shownText('Table'), findsNothing);
    expect(shownText('Try again'), findsNothing);
    expect(shownText('In another form'), findsNothing);

    // The job is not asked after, whose answer would send a message.
    await tester.pump(jobPollEvery * 2);
    expect(client.polls, hasLength(1));
    expect(client.sent, isEmpty);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('adds the cards left of each proposal, in its last showing', (
    tester,
  ) async {
    final client = FakeAssistantClient();
    await pumpChat(
      tester,
      client,
      await openAssistantStorage(tester, _kept),
      offered: false,
    );
    client.commitWith = (_) => const CommitFailed(CommitFailure.refused);
    await reach(tester, shownText('Add 2 cards').first);
    await tester.tap(shownText('Add 2 cards').first);
    await tester.pumpAndSettle();
    expect(shownText('Could not add the cards.'), findsOneWidget);

    client.commitWith = (proposal) =>
        Committed(Added(deckId: 'new', deckName: proposal.deckName, count: 2));
    for (final count in [2, 3]) {
      await reach(tester, shownText('Add 2 cards').first);
      await tester.tap(shownText('Add 2 cards').first);
      await tester.pumpAndSettle();
      expect(client.commits, hasLength(count));
    }
    expect(
      {for (final one in client.commits) one.proposal.id},
      {'more', 'again'},
    );
    // The first showing of the one shown again offers nothing, and neither
    // does the one added before.
    await reach(tester, shownText('made two'));
    expect(shownText('Add 2 cards'), findsNothing);
    expect(client.sent, isEmpty);
  });

  testWidgets('keeps what was said, and the draft, when left by back', (
    tester,
  ) async {
    final storage = await openAssistantStorage(tester, _kept);
    final container = await pumpChat(
      tester,
      FakeAssistantClient(),
      storage,
      offered: false,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shownText('open chat'), findsOneWidget);
    expect(container.read(pastConversationProvider), isTrue);
    expect(storage.getString('assistant.draft'), 'half a message');
  });

  testWidgets('closes once cleared, and keeps nothing', (tester) async {
    final storage = await openAssistantStorage(tester, _kept);
    final container = await pumpChat(
      tester,
      FakeAssistantClient(),
      storage,
      offered: false,
    );
    await tester.tap(find.byTooltip('Chat menu'));
    await tester.pumpAndSettle();
    await tester.tap(shownText('Clear chat'));
    await tester.pumpAndSettle();
    await tester.tap(shownText('Clear'));
    await tester.pumpAndSettle();
    expect(shownText('open chat'), findsOneWidget);
    expect(container.read(pastConversationProvider), isFalse);
    expect(
      Conversation.parse(storage.getString('assistant.conversation')).turns,
      isEmpty,
    );
    expect(storage.containsKey('assistant.draft'), isFalse);
  });
}
