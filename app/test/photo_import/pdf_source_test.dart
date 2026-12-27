import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/photo_import/photo_import.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('app.knowno/pdf');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  void answer(Future<Object?> Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(channel, handler);

  const file = DevicePdf('/tmp/cells.pdf', 'cells.pdf', 5);

  test('a file opens by its path, draws a page counted from 1 and is '
      'closed', () async {
    final calls = <(String, Object?)>[];
    answer((call) async {
      calls.add((call.method, call.arguments));
      return switch (call.method) {
        'open' => {'file': 4, 'pages': 24},
        'draw' => {
          'jpeg': Uint8List.fromList([1, 2]),
          'width': 1448,
          'height': 2048,
        },
        _ => null,
      };
    });
    final pages = await file.open();
    expect(pages.count, 24);
    final page = await pages.draw(3, longSide: 2048);
    expect(page.bytes, [1, 2]);
    expect((page.width, page.height), (1448, 2048));
    await pages.close();
    expect(calls.map((call) => call.$1), ['open', 'draw', 'close']);
    expect(calls[0].$2, {'path': '/tmp/cells.pdf'});
    expect(calls[1].$2, {'file': 4, 'page': 2, 'longSide': 2048});
    expect(calls[2].$2, 4);
  });

  test('a password is told from every other way it does not open', () async {
    Future<PdfRefusal> refusal([DevicePdf? picked]) async {
      try {
        await (picked ?? file).open();
      } on PdfRefused catch (refused) {
        return refused.refusal;
      }
      fail('it opened');
    }

    answer((_) async => throw PlatformException(code: 'password'));
    expect(await refusal(), PdfRefusal.password);
    answer((_) async => throw PlatformException(code: 'unreadable'));
    expect(await refusal(), PdfRefusal.unreadable);
    messenger.setMockMethodCallHandler(channel, null);
    expect(await refusal(), PdfRefusal.unreadable, reason: 'no drawing here');
    expect(
      await refusal(const DevicePdf(null, 'cells.pdf', 5)),
      PdfRefusal.unreadable,
    );
  });

  test("the picker's copy of a file is deleted once it is refused, and a "
      'file that opens or that is the user\'s own is not', () async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final temp = await Directory.systemTemp.createTemp('pdf_source');
    addTearDown(() => temp.delete(recursive: true));
    Future<(DevicePdf, File)> picked(TargetPlatform platform) async {
      debugDefaultTargetPlatformOverride = platform;
      final copy = await File('${temp.path}/cells.pdf').writeAsBytes([1]);
      return (DevicePdf(copy.path, 'cells.pdf', 1), copy);
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      answer((_) async => throw PlatformException(code: 'password'));
      final (refused, copy) = await picked(platform);
      await expectLater(refused.open(), throwsA(isA<PdfRefused>()));
      expect(copy.existsSync(), isFalse, reason: '$platform, refused');

      final (large, unopened) = await picked(platform);
      await large.forget();
      expect(unopened.existsSync(), isFalse, reason: '$platform, too large');

      answer((_) async => {'file': 1, 'pages': 2});
      final (opened, open) = await picked(platform);
      await opened.open();
      expect(open.existsSync(), isTrue, reason: '$platform, open');
    }
    final (own, file) = await picked(TargetPlatform.linux);
    await own.forget();
    expect(file.existsSync(), isTrue);
  });

  test('a page the device cannot draw is not drawn', () async {
    answer(
      (call) async => call.method == 'open'
          ? {'file': 1, 'pages': 2}
          : throw PlatformException(code: 'page'),
    );
    final pages = await file.open();
    await expectLater(
      pages.draw(1, longSide: 480),
      throwsA(isA<PageNotDrawn>()),
    );
  });
}
