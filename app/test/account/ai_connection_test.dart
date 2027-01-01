import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/account/src/ai_claude_page.dart';
import 'package:knowno/account/src/ai_connection_page.dart';
import 'package:knowno/account/src/legal.dart';
import 'package:knowno/account/src/plan.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../app_fonts.dart';
import '../word_breaks.dart';
import 'fake_account_service.dart';
import 'fake_ai_connections.dart';
import 'fake_plan.dart';

const _plus = PlanStanding(plan: Plan.plus, source: PlanSource.admin);

final _filledIn = Uri.parse(
  'https://claude.ai/customize/connectors?modal=add-custom-connector'
  '&connectorName=%EC%95%8C%EC%95%84%EB%AA%B0%EB%9D%BC'
  '&connectorUrl=https%3A%2F%2Fapi.knowno.app%2Ffunctions%2Fv1%2Fmcp',
);

const _notYet = '아직 연결되지 않았어요. 마지막 연결까지 눌렀는지 봐 주세요';

void main() {
  setUpAll(loadAppFonts);

  late FakeAiConnections ai;
  late List<Uri> opened;
  late List<String> copied;

  Future<void> pumpPage(
    WidgetTester tester, {
    List<AiConnection> connections = const [],
    List<String> notes = const [],
    Size size = const Size(400, 2400),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    void Function()? arrange,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ai = FakeAiConnections(connections);
    opened = [];
    copied = [];
    arrange?.call();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountServiceProvider.overrideWithValue(
            FakeAccountService(
              const SignedIn(
                userId: UserId('00000000-0000-4000-8000-00000000000a'),
                email: 'ada@example.com',
              ),
            ),
          ),
          planServerProvider.overrideWithValue(FakePlanServer(_plus)),
          purchaseStoreProvider.overrideWithValue(FakePurchaseStore()),
          aiConnectionsServerProvider.overrideWithValue(ai),
          aiNoteNamesProvider.overrideWithValue(notes),
          linkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.light ? lightTheme : darkTheme,
          locale: const Locale('ko'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const AiConnectionPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String words) async {
    await tester.ensureVisible(shownText(words));
    await tester.pumpAndSettle();
    await tester.tap(shownText(words));
    await tester.pumpAndSettle();
  }

  /// Goes to Claude's app and back, as the platform reports it.
  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'with nothing connected it is the two AIs to choose, and no explanation',
    (tester) async {
      await pumpPage(tester);

      expect(shownText('Claude'), findsOneWidget);
      expect(shownText('Claude 무료 요금제로도 연결할 수 있어요'), findsOneWidget);
      expect(shownText('ChatGPT'), findsOneWidget);
      expect(shownTextContaining('언제든'), findsNothing);
      expect(shownText('끊기'), findsNothing);
    },
  );

  testWidgets(
    'Claude opens the filled-in window, and coming back with the grant there says it is connected',
    (tester) async {
      await pumpPage(tester);
      await tap(tester, 'Claude');
      expect(shownText('연결 확인'), findsNothing);
      await tap(tester, 'Claude에 연결하기');
      expect(opened, [_filledIn]);
      expect(shownText('연결 확인'), findsOneWidget);
      expect(shownText('Claude 다시 열기'), findsOneWidget);

      ai.connections = [connection('c1', 'Claude')];
      await comeBack(tester);

      expect(shownText('Claude와 연결됐어요'), findsOneWidget);
      expect(shownText('1월 1일에 연결했어요'), findsOneWidget);
    },
  );

  testWidgets(
    'coming back with no grant says nothing, and a check the user asks for says it is not connected yet',
    (tester) async {
      await pumpPage(tester);
      await tap(tester, 'Claude');
      await tap(tester, 'Claude에 연결하기');
      await comeBack(tester);
      expect(shownText(_notYet), findsNothing);
      expect(shownTextContaining('이미 추가했다면'), findsNothing);

      await tap(tester, '연결 확인');
      expect(shownText(_notYet), findsOneWidget);
      expect(shownTextContaining('이미 추가했다면'), findsOneWidget);
      expect(shownText('Claude와 연결됐어요'), findsNothing);
    },
  );

  testWidgets(
    'a check that cannot read the list says so, and not that nothing is connected',
    (tester) async {
      await pumpPage(tester);
      await tap(tester, 'Claude');
      await tap(tester, 'Claude에 연결하기');
      ai.listFails = true;

      await tap(tester, '연결 확인');

      expect(shownText('연결 목록을 불러오지 못했어요'), findsOneWidget);
      expect(shownText(_notYet), findsNothing);
    },
  );

  testWidgets(
    'by hand the address is copied, Claude is opened and the check finds the connection, a step open at a time',
    (tester) async {
      await pumpPage(tester);
      await tap(tester, 'Claude');
      await tap(tester, '창이 안 열리면 직접 추가하기');
      expect(shownText('api.knowno.app/functions/v1/mcp'), findsOneWidget);

      await tap(tester, '주소 복사');
      expect(copied, ['https://api.knowno.app/functions/v1/mcp']);
      expect(find.byType(AiAddress), findsNothing);
      expect(shownText('직접 추가하는 커넥터에는 노란 확인 안내가 나와요'), findsOneWidget);

      await tap(tester, '주소 복사하기');
      expect(find.byType(AiAddress), findsOneWidget);
      await tap(tester, '주소 복사');

      await tap(tester, 'Claude 열기');
      expect(opened, [Uri.parse('https://claude.ai/customize/connectors')]);
      await tap(tester, '연결 확인');
      expect(shownText(_notYet), findsOneWidget);

      ai.connections = [connection('c1', 'Claude')];
      await comeBack(tester);
      expect(shownText('Claude와 연결됐어요'), findsOneWidget);
    },
  );

  testWidgets('ChatGPT on a phone gives the address to open on a computer', (
    tester,
  ) async {
    await pumpPage(tester);
    await tap(tester, 'ChatGPT');
    expect(shownText('컴퓨터에서 연결해 주세요'), findsOneWidget);
    await tap(tester, '주소 복사');
    expect(copied, ['https://knowno.app']);
  });

  testWidgets(
    'every grant is listed by its own name, two of a name apart, and the AIs with none are offered',
    (tester) async {
      await pumpPage(
        tester,
        connections: [
          connection('c1', 'Claude'),
          connection('c2', 'Claude'),
          connection('c3', 'Some Tool'),
        ],
      );

      expect(shownText('Claude'), findsNWidgets(2));
      expect(shownText('Some Tool'), findsOneWidget);
      expect(shownText('끊기'), findsNWidgets(3));
      expect(shownText('더 연결하기'), findsOneWidget);
      expect(shownText('ChatGPT'), findsOneWidget);
    },
  );

  testWidgets(
    'what to say names the user\'s notes, and with none names none, and a tap copies it',
    (tester) async {
      await pumpPage(
        tester,
        connections: [connection('c1', 'Claude')],
        notes: ['한국사 조선', '토익 단어'],
      );
      expect(shownText('Claude에서 이렇게 말해 보세요'), findsOneWidget);
      expect(shownText('한국사 조선 노트에 카드를 더해 줘'), findsOneWidget);
      await tap(tester, '토익 단어 노트에서 틀린 곳을 고쳐 줘');
      expect(copied, ['토익 단어 노트에서 틀린 곳을 고쳐 줘']);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpPage(tester, connections: [connection('c1', 'Claude')]);
      expect(shownText('이 글에서 외울 것만 카드로 만들어 줘'), findsOneWidget);
      expect(shownTextContaining('노트에'), findsNothing);
    },
  );

  testWidgets(
    'cutting asks first, and takes the connection off the list only once the server has',
    (tester) async {
      await pumpPage(tester, connections: [connection('c1', 'Claude')]);

      await tap(tester, '끊기');
      expect(shownText('Claude 연결을 끊을까요?'), findsOneWidget);
      await tap(tester, '취소');
      expect(ai.revoked, isEmpty);

      final revoking = ai.revoking = Completer<void>();
      await tap(tester, '끊기');
      await tester.tap(shownText('연결 끊기'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(shownText('1월 1일에 연결했어요'), findsOneWidget);
      revoking.complete();
      await tester.pumpAndSettle();
      expect(ai.revoked, ['c1']);
      expect(shownText('1월 1일에 연결했어요'), findsNothing);
    },
  );

  testWidgets(
    'the connection just made is said until that one is cut, with another left',
    (tester) async {
      await pumpPage(tester);
      await tap(tester, 'Claude');
      await tap(tester, 'Claude에 연결하기');
      ai.connections = [
        connection('c1', 'Claude'),
        connection('c2', 'ChatGPT'),
        connection('c3', 'Other App'),
      ];
      await comeBack(tester);

      /// Cuts the connection listed [at] that place.
      Future<void> cut(int at) async {
        await tester.ensureVisible(shownText('끊기').at(at));
        await tester.pumpAndSettle();
        await tester.tap(shownText('끊기').at(at));
        await tester.pumpAndSettle();
        await tap(tester, '연결 끊기');
      }

      await cut(2);
      expect(shownText('Other App'), findsNothing);
      expect(shownText('Claude와 연결됐어요'), findsOneWidget);

      ai.revokeFails = true;
      await cut(0);
      expect(shownText('연결을 끊지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(shownText('Claude와 연결됐어요'), findsOneWidget);

      ai.revokeFails = false;
      await cut(0);
      expect(shownText('Claude와 연결됐어요'), findsNothing);
      expect(shownTextContaining('Claude에서 이렇게'), findsNothing);
      expect(shownTextContaining('ChatGPT에서 이렇게'), findsOneWidget);
    },
  );

  testWidgets('a cut that fails is said and leaves the connection', (
    tester,
  ) async {
    await pumpPage(tester, connections: [connection('c1', 'Claude')]);
    ai.revokeFails = true;

    await tap(tester, '끊기');
    await tap(tester, '연결 끊기');

    expect(shownText('연결을 끊지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    expect(shownText('1월 1일에 연결했어요'), findsOneWidget);
    expect(shownText('끊기'), findsOneWidget);
  });

  testWidgets(
    'a list that cannot be read is said to be unread, and a tap reads it again',
    (tester) async {
      await pumpPage(
        tester,
        connections: [connection('c1', 'Claude')],
        arrange: () => ai.listFails = true,
      );

      expect(shownText('연결 목록을 불러오지 못했어요'), findsOneWidget);
      expect(shownText('ChatGPT'), findsNothing);
      expect(ai.reads, 1, reason: 'not read again unasked');

      ai.listFails = false;
      await tap(tester, '다시 시도');
      expect(shownText('1월 1일에 연결했어요'), findsOneWidget);
    },
  );

  testWidgets(
    'a screen reader is told which connection a button cuts, a step\'s words without the marks of bold, and nothing of the drawings',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPage(tester, connections: [connection('c3', 'Some Tool')]);
      expect(find.bySemanticsLabel('Some Tool 연결 끊기'), findsOneWidget);

      await tap(tester, 'Claude');
      expect(find.bySemanticsLabel('주소를 확인하고 계속을 눌러요'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('서버 URL|연결되지 않음')), findsNothing);
      semantics.dispose();
    },
  );

  testWidgets(
    'at 320 wide with the largest text every page is laid out whole',
    (tester) async {
      for (final brightness in Brightness.values) {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpPage(
          tester,
          size: const Size(320, 640),
          textScale: 3.2,
          brightness: brightness,
          connections: [connection('c3', 'Some Tool with a long name')],
          notes: ['아주 긴 노트 이름을 가진 한국사 조선 후기'],
        );
        await tap(tester, '끊기');
        await tap(tester, '취소');
        await tap(tester, 'ChatGPT');
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tap(tester, 'Claude');
        await tap(tester, 'Claude에 연결하기');
        await tap(tester, '연결 확인');
        await tap(tester, '창이 안 열리면 직접 추가하기');
        await tap(tester, '주소 복사');
        await tap(tester, 'Claude 열기');
        await tap(tester, '연결 확인');
        expect(tester.takeException(), isNull, reason: '$brightness');
      }
    },
  );
}
