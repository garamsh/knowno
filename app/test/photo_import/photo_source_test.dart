import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/photo_import/photo_import.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a photo whose file is gone by its turn is unreadable, and one still '
      'there is read', () async {
    final temp = await Directory.systemTemp.createTemp('photo_source');
    addTearDown(() => temp.delete(recursive: true));
    final kept = File('${temp.path}/kept.jpg')
      ..writeAsBytesSync(testPhoto.bytes);
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      picker,
      (_) async => [kept.path, '${temp.path}/gone.jpg'],
    );
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));

    final picked = (await const DevicePhotoSource().pickFromLibrary(limit: 2))!;
    expect((await picked[0]()).width, testPhoto.width);
    await expectLater(picked[1](), throwsA(isA<PhotoUnreadable>()));
  });
}
