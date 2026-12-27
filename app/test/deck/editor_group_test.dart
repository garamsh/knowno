import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/deck/src/editor_group.dart';
import 'package:knowno/design/app_text_field.dart';
import 'package:knowno/design/theme.dart';

/// The border [label]'s field draws now.
BorderSide _border(WidgetTester tester, Key key) {
  final decorator = tester.widget<InputDecorator>(
    find.descendant(of: find.byKey(key), matching: find.byType(InputDecorator)),
  );
  final decoration = decorator.decoration;
  final border = decoration.errorText != null
      ? decorator.isFocused
            ? decoration.focusedErrorBorder
            : decoration.errorBorder
      : decorator.isFocused
      ? decoration.focusedBorder
      : decoration.enabledBorder;
  return border!.borderSide;
}

void main() {
  const inGroup = Key('in a group');
  const wrong = Key('in a group, wrong');
  const alone = Key('alone');

  for (final (name, theme, colors) in [
    ('light', lightTheme, AppColors.light),
    ('dark', darkTheme, AppColors.dark),
  ]) {
    testWidgets('a field in a 칸 draws no border while it is typed in, and one '
        'alone the accent 2 wide, in the $name theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Column(
              children: [
                EditorGroup(
                  children: [
                    AppTextField(key: inGroup),
                    AppTextField(key: wrong, errorText: 'Empty'),
                  ],
                ),
                AppTextField(key: alone),
              ],
            ),
          ),
        ),
      );
      expect(_border(tester, alone), BorderSide(color: colors.outline));

      for (final key in [inGroup, wrong]) {
        expect(_border(tester, key), BorderSide.none);
        await tester.tap(find.byKey(key));
        await tester.pump();
        expect(_border(tester, key), BorderSide.none);
      }
      await tester.tap(find.byKey(alone));
      await tester.pump();
      expect(
        _border(tester, alone),
        BorderSide(color: colors.accent, width: 2),
      );
    });
  }
}
