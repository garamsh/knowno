import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/design/app_button.dart';
import 'package:knowno/design/app_list_row.dart';
import 'package:knowno/design/app_search_field.dart';
import 'package:knowno/design/bottom_actions.dart';
import 'package:knowno/design/screen_skeleton.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../word_breaks.dart';

const _phone = Size(390, 844);

Future<void> _pump(
  WidgetTester tester, {
  bool topLevel = false,
  bool userTitle = false,
  bool actions = true,
  bool search = true,
  bool bottom = true,
  String name = 'Screen title',
  double scale = 1,
}) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: ScreenSkeleton(
        title: name,
        topLevel: topLevel,
        userTitle: userTitle,
        actions: actions
            ? AppButton(
                label: 'Add',
                variant: AppButtonVariant.tonal,
                size: AppButtonSize.header,
                onPressed: () {},
              )
            : null,
        search: search ? AppSearchField(hint: 'Find', onChanged: (_) {}) : null,
        body: const [
          SliverToBoxAdapter(child: AppListRow(title: 'A row in the body')),
        ],
        bottom: bottom
            ? BottomActions(
                secondary: AppButton(
                  label: 'Save',
                  size: AppButtonSize.cta,
                  onPressed: () {},
                ),
              )
            : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Rect _rect(WidgetTester tester, Finder finder) => tester.getRect(finder);

void main() {
  final title = find.text('Screen title');
  final add = find.ancestor(
    of: shownText('Add'),
    matching: find.byType(AppButton),
  );
  final search = find.byType(AppSearchField);
  final row = find.byType(AppListRow);
  final save = find.ancestor(
    of: shownText('Save'),
    matching: find.byType(AppButton),
  );

  testWidgets(
    'a screen with a way back holds it, the title and the actions on one row and, under it in order, the search, the body and the primary at the foot',
    (tester) async {
      await _pump(tester, name: 'Tab');
      final title = find.text('Tab');

      expect(find.byType(AppBar), findsNothing);
      final back = find.byType(BackButton);
      final middle = _rect(tester, title).center.dy;
      expect(
        _rect(tester, back).center.dy,
        moreOrLessEquals(middle, epsilon: 1),
      );
      expect(
        _rect(tester, add).center.dy,
        moreOrLessEquals(middle, epsilon: 1),
      );
      final header = _rect(tester, find.byType(ScreenHeader));
      final order = [search, row, save].map((f) => _rect(tester, f).top);
      expect(order.toList()..sort(), order.toList(), reason: 'slot order');
      expect(_rect(tester, search).top, greaterThanOrEqualTo(header.bottom));
      expect(_rect(tester, search).height, AppSize.search);
      expect(
        tester.getSemantics(title),
        matchesSemantics(label: 'Tab', isHeader: true),
      );
    },
  );

  testWidgets(
    'a long name takes a second line under the first, the back arrow and the actions level with the first',
    (tester) async {
      await _pump(tester, userTitle: true, name: 'Tab');
      final back = _rect(tester, find.byType(BackButton));
      final action = _rect(tester, add);
      final under = _rect(tester, search).top;

      const long = 'Screen title with words enough for a second line';
      await _pump(tester, userTitle: true, name: long);

      expect(_rect(tester, find.byType(BackButton)), back);
      expect(_rect(tester, add), action);
      expect(_rect(tester, search).top, greaterThan(under));
    },
  );

  testWidgets(
    'every slot sits between the gutters, the actions ending on the right one',
    (tester) async {
      await _pump(tester);

      const left = AppSpace.gutter;
      final right = _phone.width - AppSpace.gutter;
      expect(_rect(tester, search).left, left);
      expect(_rect(tester, search).right, right);
      expect(_rect(tester, row).left, left);
      expect(_rect(tester, row).right, right);
      expect(_rect(tester, save).left, left);
      expect(_rect(tester, save).right, right);
      expect(_rect(tester, add).right, right);
    },
  );

  testWidgets(
    'a top-level screen has no way back: its title starts on the left gutter, at the height of any other screen\'s',
    (tester) async {
      await _pump(tester, name: 'Tab');
      final tab = find.text('Tab');
      final top = _rect(tester, tab).top;
      final under = _rect(tester, search).top;

      await _pump(tester, topLevel: true, name: 'Tab');

      expect(find.byType(BackButton), findsNothing);
      expect(_rect(tester, tab).left, AppSpace.gutter);
      expect(_rect(tester, tab).top, top);
      expect(_rect(tester, search).top, under);
      expect(_rect(tester, add).right, _phone.width - AppSpace.gutter);
    },
  );

  testWidgets('a slot left out draws nothing, and the body stays', (
    tester,
  ) async {
    await _pump(tester, actions: false, search: false, bottom: false);

    expect(add, findsNothing);
    expect(search, findsNothing);
    expect(find.byType(BottomActions), findsNothing);
    expect(row, findsOneWidget);
    expect(_rect(tester, row).left, AppSpace.gutter);
  });

  testWidgets(
    'a title the user wrote is drawn in the name type, the screen\'s own in the title type',
    (tester) async {
      await _pump(tester);
      expect(
        tester.widget<Text>(title).style!.fontSize,
        AppType.deckTitle.fontSize,
      );
      expect(
        tester.widget<Text>(title).style!.fontFamily,
        AppType.deckTitle.fontFamily,
      );

      await _pump(tester, userTitle: true);
      final written = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && w.semanticsLabel == 'Screen title',
        ),
      );
      expect(written.style!.fontFamily, AppType.deckName.fontFamily);
      expect(written.style!.fontWeight, AppType.deckName.fontWeight);
      expect(written.maxLines, 2);
    },
  );
}
