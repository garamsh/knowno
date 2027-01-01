import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/study/study.dart';

import 'device.dart';
import 'fake_sync_server.dart';

const _ada = UserId('a1a1a1a1-0000-4000-8000-000000000001');

void main() {
  late FakeSyncServer server;
  late Device phone;
  late Device tablet;

  setUp(() async {
    server = FakeSyncServer(_ada);
    final scheduler = await Scheduler.load();
    phone = Device('phone', server, scheduler);
    tablet = Device('tablet', server, scheduler);
  });

  tearDown(() async {
    await phone.db.close();
    await tablet.db.close();
  });

  test('a time picked on one device reaches another, and the later pick '
      'wins', () async {
    await phone.study.saveStudyTimeChoice(20, at: phone.now);
    await phone.sync(_ada);
    await tablet.sync(_ada);
    expect(await tablet.study.studyTimeChoice(), 20);

    await phone.study.saveStudyTimeChoice(
      30,
      at: phone.now.add(const Duration(minutes: 1)),
    );
    await tablet.study.saveStudyTimeChoice(
      60,
      at: phone.now.add(const Duration(minutes: 2)),
    );
    await tablet.sync(_ada);
    await phone.sync(_ada);
    expect(await phone.study.studyTimeChoice(), 60);
    expect(server.studyTimeChoices[_ada]?.minutes, 60);
  });

  test('a pick leaves the older daily minutes as they were', () async {
    await phone.study.saveStudyTimeChoice(30, at: phone.now);
    await phone.sync(_ada);

    expect(await phone.study.dailyMinutes(), isNull);
    expect(server.studySettings, isEmpty);
  });

  test('a pick the server refuses gives way to its own, and the sync goes '
      'on', () async {
    await phone.study.saveStudyTimeChoice(20, at: phone.now);
    await phone.sync(_ada);
    await phone.study.saveStudyTimeChoice(
      30,
      at: phone.now.add(const Duration(minutes: 1)),
    );
    server.refuses = (row) => '42501';
    await phone.sync(_ada);

    expect(await phone.study.studyTimeChoice(), 20);
  });

  test('a pick the server refuses is dropped where it has none', () async {
    await phone.study.saveStudyTimeChoice(30, at: phone.now);
    server.refuses = (row) => '42501';
    await phone.sync(_ada);

    expect(await phone.study.studyTimeChoice(), isNull);
  });
}
