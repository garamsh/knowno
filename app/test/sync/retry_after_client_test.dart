import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:knowno/sync/sync.dart';

void main() {
  final start = DateTime.utc(2026, 12, 27, 9);
  late DateTime now;
  late http.Response answer;
  late RetryAfterClient client;

  setUp(() {
    now = start;
    client = RetryAfterClient(
      MockClient((_) async => answer),
      clock: () => now,
    );
  });

  Future<Duration> after(
    int status,
    Map<String, String> headers, {
    String path = '/rest/v1/cards',
  }) async {
    answer = http.Response('', status, headers: headers);
    await client.get(Uri.parse('https://example.test$path'));
    return client.remaining;
  }

  test('keeps the wait a 429 or 503 names until it has passed', () async {
    for (final status in [429, 503]) {
      now = start;
      expect(
        await after(status, {'retry-after': '60'}),
        const Duration(seconds: 60),
      );
      now = start.add(const Duration(seconds: 45));
      expect(client.remaining, const Duration(seconds: 15));
      now = start.add(const Duration(seconds: 61));
      expect(client.remaining, Duration.zero);
    }
  });

  test(
    "reads a date on the server's clock, or on the device's without one",
    () async {
      const date = 'Sun, 27 Dec 2026 09:02:00 GMT';
      expect(
        await after(429, {'retry-after': date}),
        const Duration(minutes: 2),
      );
      // The device's clock is an hour behind the server's.
      now = start.subtract(const Duration(hours: 1));
      expect(
        await after(429, {
          'retry-after': date,
          'date': 'Sun, 27 Dec 2026 09:01:00 GMT',
        }),
        const Duration(minutes: 1),
      );
    },
  );

  for (final value in [
    '3600',
    '99999999999999999999999999',
    'Mon, 27 Dec 2027 09:00:00 GMT',
  ]) {
    test('cuts a wait of $value to 15 minutes', () async {
      expect(
        await after(429, {'retry-after': value}),
        const Duration(minutes: 15),
      );
    });
  }

  for (final value in [
    '',
    '0',
    '-5',
    '1.5',
    'soon',
    'Sun, 27 Dec 2026 08:00:00 GMT',
  ]) {
    test('takes no wait from "$value"', () async {
      expect(await after(429, {'retry-after': value}), Duration.zero);
      // Control: a value of the right form is taken.
      expect(
        await after(429, {'retry-after': '5'}),
        const Duration(seconds: 5),
      );
    });
  }

  test('takes a wait from the tables and the files alone', () async {
    const headers = {'retry-after': '60'};
    expect(await after(429, {}), Duration.zero);
    for (final path in ['/functions/v1/assistant', '/auth/v1/otp']) {
      expect(await after(429, headers, path: path), Duration.zero);
    }
    expect(
      await after(429, headers, path: '/storage/v1/object/media/a'),
      const Duration(seconds: 60),
    );
  });

  test(
    'ends the wait on an answer to a later request, not to one sent before',
    () async {
      final slow = Completer<http.Response>();
      client = RetryAfterClient(
        MockClient(
          (request) async =>
              request.url.path == '/rest/v1/slow' ? slow.future : answer,
        ),
        clock: () => now,
      );
      final early = client.get(Uri.parse('https://example.test/rest/v1/slow'));
      expect(await after(429, {'retry-after': '60'}), isNot(Duration.zero));
      slow.complete(http.Response('', 200));
      await early;
      expect(client.remaining, isNot(Duration.zero));
      expect(
        await after(200, {}, path: '/functions/v1/assistant'),
        isNot(Duration.zero),
      );
      expect(await after(200, {}), Duration.zero);
    },
  );

  test('a clock set back does not lengthen the wait', () async {
    await after(429, {'retry-after': '60'});
    now = start.subtract(const Duration(days: 1));
    expect(client.remaining, Duration.zero);
  });
}
