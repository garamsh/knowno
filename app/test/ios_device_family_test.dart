import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the iOS app is built for the iPhone alone', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    final families = RegExp(r'TARGETED_DEVICE_FAMILY = ([^;]+);')
        .allMatches(project)
        .map((match) => match.group(1))
        .toList();
    // The project's Debug, Release and Profile, which its targets inherit.
    expect(families, ['1', '1', '1']);
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      isNot(contains('~ipad')),
    );
  });
}
