import 'package:flutter_test/flutter_test.dart';
import 'package:knowno/account/account.dart';
import 'package:knowno/deck/deck.dart';
import 'package:knowno/study/study.dart';

import 'device.dart';
import 'fake_sync_server.dart';

const _ada = UserId('a1a1a1a1-0000-4000-8000-000000000001');
const _deck = DeckId('d1d1d1d1-0000-4000-8000-000000000001');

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

  Future<String?> day(Device device) async =>
      (await device.study.exam()).row?.examDate;

  test('an exam saved on one device reaches another, and so does its '
      'turning off', () async {
    await phone.study.saveExam('2027-01-31', {_deck}, at: phone.now);
    await phone.sync(_ada);
    await tablet.sync(_ada);
    expect(await day(tablet), '2027-01-31');
    expect((await tablet.study.exam()).row?.deckIds, _deck.value);

    tablet.now = tablet.now.add(const Duration(minutes: 1));
    await tablet.study.saveExam(null, const {}, at: tablet.now);
    await tablet.sync(_ada);
    await phone.sync(_ada);
    expect((await phone.study.exam()).row, isNotNull);
    expect(await day(phone), isNull);
    expect(server.exams[_ada]?.deckIds, '');
  });

  test('a change the server refuses gives way to its exam, and the sync '
      'goes on', () async {
    await phone.study.saveExam('2027-01-31', {_deck}, at: phone.now);
    await phone.sync(_ada);
    phone.now = phone.now.add(const Duration(minutes: 1));
    await phone.study.saveExam('2027-03-31', {_deck}, at: phone.now);
    server.refuses = (row) => '42501';
    await phone.sync(_ada);

    expect(await day(phone), '2027-01-31');
    expect((await phone.study.exam()).row?.dirty, isFalse);
  });

  test('an exam the server refuses is dropped where it has none', () async {
    await phone.study.saveExam('2027-01-31', {_deck}, at: phone.now);
    server.refuses = (row) => '42501';
    await phone.sync(_ada);

    expect((await phone.study.exam()).row, isNull);
  });

  test("the server's opening reaches the device", () async {
    server.examOpen.add(_ada);
    await phone.sync(_ada);
    expect((await phone.study.exam()).openEarly, isTrue);

    server.examOpen.clear();
    await phone.sync(_ada);
    expect((await phone.study.exam()).openEarly, isFalse);
  });
}
