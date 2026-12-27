import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/deck/src/label_presets.dart';
import 'package:knowno/deck/src/label_presets_screen.dart';
import 'package:knowno/design/app_icon.dart';
import 'package:knowno/design/app_text_field.dart';
import 'package:knowno/design/screen_skeleton.dart';
import 'package:knowno/design/theme.dart';
import 'package:knowno/l10n/app_localizations.dart';

import '../find_glyph.dart';
import '../contrast.dart';
import '../study/study_storage.dart';
import '../word_breaks.dart';

/// Presets a device stored, in the user's order.
const _seed = [LabelPreset('명', 'noun'), LabelPreset('동', 'verb')];

/// The 라벨 row on a settings screen of its own, over device storage in
/// memory holding [presets], which a device otherwise has none of.
Future<SharedPreferencesWithCache> _open(
  WidgetTester tester, {
  List<LabelPreset> presets = const [],
  ThemeMode themeMode = ThemeMode.light,
}) async {
  final storage = await openStudyStorage(tester);
  if (presets.isNotEmpty) {
    await tester.runAsync(() => saveLabelPresets(storage, null, presets));
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [deckStorageProvider.overrideWithValue(storage)],
      child: MaterialApp(
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: PartOfSpeechPresetsRow()),
      ),
    ),
  );
  await tester.tap(find.text('Labels'));
  await tester.pumpAndSettle();
  return storage;
}

List<String> _shown(WidgetTester tester) => [
  for (final row in tester.widgetList<Semantics>(
    find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label?.startsWith('Edit ') ?? false),
    ),
  ))
    row.properties.label!,
];

/// How many presets the screen lists, those scrolled out of view included.
int _count(WidgetTester tester) => tester
    .widget<SliverReorderableList>(
      find.byType(SliverReorderableList, skipOffstage: false),
    )
    .itemCount;

/// The screen's list, apart from any field's own scrolling.
final _list = find
    .descendant(
      of: find.byType(ScreenSkeleton),
      matching: find.byType(Scrollable),
    )
    .first;

/// The drag handle of the [index]th preset.
Finder _handle(int index) => findGlyph(AppGlyph.reorder).at(index);

/// Chooses [action] in the menu of the preset [label].
Future<void> _act(WidgetTester tester, String label, String action) async {
  await tester.tap(find.byTooltip('$label menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action).last);
  await tester.pumpAndSettle();
}

List<String> _stored(SharedPreferencesWithCache storage) => [
  for (final preset in labelPresets(storage, null))
    '${preset.label}:${preset.name}',
];

void main() {
  group('presets are kept by account', () {
    const ada = 'ada', bob = 'bob';
    List<String> of(SharedPreferencesWithCache storage, String? owner) => [
      for (final preset in labelPresets(storage, owner)) preset.label,
    ];

    testWidgets(
      'one account sees none of another\'s, and its own again on return, until it is deleted',
      (tester) async {
        final storage = await openStudyStorage(tester);
        await saveLabelPresets(storage, ada, _seed);
        expect(of(storage, bob), isEmpty);
        await saveLabelPresets(storage, bob, const [LabelPreset('구')]);
        expect(of(storage, ada), ['명', '동']);
        expect(of(storage, bob), ['구']);

        await deleteLabelPresets(storage, ada);
        expect(of(storage, ada), isEmpty);
        expect(of(storage, bob), ['구']);
      },
    );

    testWidgets(
      'those an older build kept for the device become the account\'s signed in as this build first opens, and no one\'s with none',
      (tester) async {
        const old = '[{"label":"명","name":"noun"}]';
        for (final (first, adaSees) in [
          (ada, ['명']),
          (null, <String>[]),
        ]) {
          final storage = await openStudyStorage(tester);
          await storage.setString('labelPresets', old);
          expect(of(storage, ada), isEmpty);
          await nameLabelPresets(storage, first);
          // A later opening hands them to no one else.
          await nameLabelPresets(storage, bob);
          expect(of(storage, ada), adaSees);
          expect(of(storage, bob), isEmpty);
          expect(storage.getString('labelPresets'), contains('명'));
        }
      },
    );
  });

  testWidgets(
    'the row opens the screen, which with no stored presets lists none and offers only "Add label"',
    (tester) async {
      final storage = await _open(tester);
      expect(find.byType(PartOfSpeechPresetsScreen), findsOneWidget);
      expect(_count(tester), 0);
      expect(_shown(tester), isEmpty);
      expect(
        find.text(
          'They appear above the keyboard in this order as you write a card.',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Add label'), findsOneWidget);
      expect(_stored(storage), isEmpty, reason: 'opening stores nothing');
    },
  );

  testWidgets('stored presets are listed as they were stored', (tester) async {
    final storage = await _open(tester, presets: _seed);
    expect(_count(tester), 2);
    expect(_shown(tester), ['Edit 명 noun', 'Edit 동 verb']);
    expect(_stored(storage), ['명:noun', '동:verb']);
  });

  testWidgets(
    'a preset is added, renamed and removed, each change stored on the device at once',
    (tester) async {
      final storage = await _open(tester);
      expect(_stored(storage), isEmpty, reason: 'nothing stored yet');

      await tester.scrollUntilVisible(find.bySemanticsLabel('Add label'), 200);
      await tester.tap(find.bySemanticsLabel('Add label'));
      await tester.pumpAndSettle();
      await tester.enterText(widgetWithShownText(AppTextField, 'Label'), '숙어');
      await tester.enterText(
        widgetWithShownText(AppTextField, 'Name (optional)'),
        'idiom',
      );
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(_stored(storage), ['숙어:idiom']);

      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Edit 숙어 idiom'),
        200,
      );
      await tester.tap(find.bySemanticsLabel('Edit 숙어 idiom'));
      await tester.pumpAndSettle();
      await tester.enterText(widgetWithShownText(AppTextField, 'Label'), '관용');
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(_stored(storage).last, '관용:idiom');

      await _act(tester, '관용', 'Delete');
      expect(_stored(storage), isEmpty);
    },
  );

  testWidgets(
    "the editing row draws each field's label inside the row, above its "
    'field, not over its border',
    (tester) async {
      await _open(tester);
      await tester.scrollUntilVisible(find.bySemanticsLabel('Add label'), 200);
      await tester.tap(find.bySemanticsLabel('Add label'));
      await tester.pumpAndSettle();
      for (final (index, label) in ['Label', 'Name (optional)'].indexed) {
        final field = find.byType(InputDecorator).at(index);
        final row = tester.getRect(
          find.ancestor(of: field, matching: find.byType(Row)).first,
        );
        final text = tester.getRect(shownText(label));
        final border = tester.getRect(field);
        expect(text.top, greaterThanOrEqualTo(row.top), reason: label);
        expect(text.bottom, lessThanOrEqualTo(border.top), reason: label);
      }
    },
  );

  testWidgets(
    'an empty label is refused with a message, and an added row left empty goes',
    (tester) async {
      final storage = await _open(tester, presets: _seed);
      await tester.tap(find.bySemanticsLabel('Edit 명 noun'));
      await tester.pumpAndSettle();
      await tester.enterText(widgetWithShownText(AppTextField, 'Label'), ' ');
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Write a label'), findsOneWidget);
      expect(_stored(storage), ['명:noun', '동:verb'], reason: 'nothing stored');

      await tester.enterText(widgetWithShownText(AppTextField, 'Label'), '명');
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Write a label'), findsNothing, reason: 'control');

      await tester.scrollUntilVisible(find.bySemanticsLabel('Add label'), 200);
      await tester.tap(find.bySemanticsLabel('Add label'));
      await tester.pumpAndSettle();
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Write a label'), findsNothing);
      expect(_count(tester), 2, reason: 'the empty row went');
    },
  );

  testWidgets(
    'a preset moves up or down through its menu, without a drag, and the order is stored',
    (tester) async {
      final storage = await _open(tester, presets: _seed);
      await _act(tester, '동', 'Move up');
      expect(_shown(tester).take(2), ['Edit 동 verb', 'Edit 명 noun']);
      expect(_stored(storage).take(2), ['동:verb', '명:noun']);

      await tester.tap(find.byTooltip('동 menu'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<PopupMenuItem<dynamic>>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is PopupMenuItem &&
                    (widget.child as Text?)?.data == 'Move up',
              ),
            )
            .enabled,
        isFalse,
        reason: 'the first cannot move up',
      );
      await tester.tap(find.text('Move down'));
      await tester.pumpAndSettle();
      expect(_stored(storage).take(2), ['명:noun', '동:verb']);
    },
  );

  testWidgets(
    'a preset moves by a drag on its handle, and the order is stored',
    (tester) async {
      final storage = await _open(tester, presets: _seed);
      final handle = _handle(1);
      final gesture = await tester.startGesture(tester.getCenter(handle));
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_stored(storage).take(2), ['동:verb', '명:noun']);
    },
  );

  testWidgets(
    'while a preset is added or edited, no other preset moves or goes, so nothing half-typed is stored',
    (tester) async {
      final storage = await _open(tester, presets: _seed);
      PopupMenuButton<Object?> menu(String label) => tester.widget(
        find.ancestor(
          of: find.byTooltip('$label menu'),
          matching: find.byWidgetPredicate(
            (widget) => widget is PopupMenuButton,
          ),
        ),
      );
      expect(menu('명').enabled, isTrue, reason: 'control: idle');

      await tester.scrollUntilVisible(
        find.bySemanticsLabel('Add label'),
        200,
        scrollable: _list,
      );
      await tester.tap(find.bySemanticsLabel('Add label'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('명 menu'),
        -200,
        scrollable: _list,
      );
      expect(menu('명').enabled, isFalse);
      // A drag on a handle moves nothing either.
      final gesture = await tester.startGesture(tester.getCenter(_handle(1)));
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_stored(storage), [
        '명:noun',
        '동:verb',
      ], reason: 'nothing stored meanwhile');

      await tester.scrollUntilVisible(
        shownText('Done'),
        200,
        scrollable: _list,
      );
      await tester.enterText(widgetWithShownText(AppTextField, 'Label'), '숙어');
      await tester.tap(shownText('Done'));
      await tester.pumpAndSettle();
      expect(_stored(storage).last, '숙어:');
      expect(_stored(storage).take(2), [
        '명:noun',
        '동:verb',
      ], reason: 'the drag moved nothing');
      expect(
        _stored(storage).where((preset) => preset.startsWith(':')),
        isEmpty,
        reason: 'no empty preset',
      );
      await tester.scrollUntilVisible(
        find.byTooltip('명 menu'),
        -200,
        scrollable: _list,
      );
      expect(menu('명').enabled, isTrue, reason: 'done, it can go');
    },
  );

  for (final scale in [1.0, 3.12]) {
    testWidgets(
      'at text scale $scale on a 390 wide phone the label being edited shows '
      'whole in its field, which keeps its 64 at the default size',
      (tester) async {
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _open(tester, presets: _seed);
        await tester.scrollUntilVisible(
          find.bySemanticsLabel('Edit 명 noun'),
          100,
          scrollable: _list,
        );
        await tester.ensureVisible(find.bySemanticsLabel('Edit 명 noun'));
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('Edit 명 noun'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final field = widgetWithShownText(AppTextField, 'Label');
        final editable = tester
            .state<EditableTextState>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .renderEditable;
        expect(editable.text?.toPlainText(), '명');
        expect(
          editable.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(editable.size.width),
        );
        if (scale == 1.0) {
          // Control: at the default size the field is as wide as before.
          expect(tester.getSize(field).width, 64);
        }
        // Clear of the group's rounded corner, where the group's rows start.
        final group = find.ancestor(of: field, matching: find.byType(Material));
        expect(
          tester.getTopLeft(field).dx - tester.getTopLeft(group.first).dx,
          16,
        );
      },
    );
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'in the ${mode.name} theme the screen meets the tap target, label and contrast guidelines, a preset being edited included',
      (tester) async {
        await _open(tester, presets: _seed, themeMode: mode);
        await tester.tap(find.bySemanticsLabel('Edit 명 noun'));
        await tester.pumpAndSettle();
        final handle = tester.ensureSemantics();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expectScreenTextReadable(tester);
        handle.dispose();
      },
    );
  }
}
