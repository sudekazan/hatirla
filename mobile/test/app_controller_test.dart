import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/protocol/protocol.dart';

import 'support/app_env.dart';
import 'support/fake_server.dart';

/// 2027-01-20 10:00 yerel saat.
final at = DateTime(2027, 1, 20, 10);

Future<T> on<T>(DateTime t, Future<T> Function() f) =>
    withClock(Clock.fixed(t), f);

Future<AppEnv> enrolled([FakeServer? server]) async {
  final e = await AppEnv.create(server);
  e.fake.now = () => at.toUtc();
  expect(await e.enroller.enroll('K7M4QX'), isNull);
  return e;
}

void main() {
  test('no token shows enroll', () async {
    final e = await AppEnv.create();
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.enroll);
    expect(e.fake.requests, isEmpty);
  });

  test('fresh enrollment goes to setup', () async {
    final e = await enrolled();
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.setup);
    expect(e.app.state, isA<NeedsSetup>());
    expect(e.reminders.calls, 1);
  });

  test('enroll with server history goes to home', () async {
    final e = await enrolled(
      FakeServer(history: {0, 1, 2, 3, 4, 5}, session1Date: '2027-01-10')
        ..status = 'active',
    );
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.home);
    final s = e.app.state as StartSession;
    expect((s.index, s.gapDays), (6, null));
    expect(e.app.dotsDone, 5);
  });

  test('stale unfinished session is finalized on start', () async {
    final e = await enrolled();
    final s0 = await e.sessions.startSession(
      index: 0,
      localDate: LocalDate(2027, 1, 18),
      startedAt: DateTime.utc(2027, 1, 18, 7),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await e.sessions.finishSession(
      s0,
      endedAt: DateTime.utc(2027, 1, 18, 7, 10),
      completed: true,
    );
    final s1 = await e.sessions.startSession(
      index: 1,
      localDate: LocalDate(2027, 1, 19),
      startedAt: DateTime.utc(2027, 1, 19, 7),
      tzOffsetMinutes: 180,
      gapDays: 1,
      appVersion: '0.1.0+1',
    );
    e.fake.online = false;
    await on(at, e.app.start);
    final rec = (await e.sessions.records()).firstWhere((r) => r.id == s1);
    expect((rec.completed, rec.finalized), (false, true));
    expect((await e.sessions.syncSummary()).pending, 2);
    expect((e.app.state as StartSession).index, 2);
    expect(e.app.screen, AppScreen.home);
  });

  test('pending sessions are uploaded on start', () async {
    final e = await enrolled();
    final s0 = await e.sessions.startSession(
      index: 0,
      localDate: LocalDate(2027, 1, 19),
      startedAt: DateTime.utc(2027, 1, 19, 7),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await e.sessions.finishSession(
      s0,
      endedAt: DateTime.utc(2027, 1, 19, 7, 10),
      completed: true,
    );
    await on(at, e.app.start);
    expect(e.fake.sessions.keys, [s0]);
  });

  test('unfinished setup session resumes setup', () async {
    final e = await enrolled();
    await e.sessions.startSession(
      index: 0,
      localDate: LocalDate.fromDateTime(at),
      startedAt: at.toUtc(),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await on(at, e.app.start);
    expect(e.app.state, isA<ResumeSession>());
    expect(e.app.screen, AppScreen.setup);
  });

  test('revoked device shows revoked screen', () async {
    final e = await enrolled();
    e.fake.revokedTokens.addAll(e.fake.tokens);
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.revoked);
    expect(await e.settings.getDeviceRevoked(), isTrue);
  });

  test('withdrawn status shows thanks', () async {
    final e = await enrolled();
    e.fake.status = 'withdrawn';
    await on(at, e.app.start);
    expect(e.app.state, isA<Withdrawn>());
    expect(e.app.screen, AppScreen.thanks);
  });

  test('offline start still works from local data', () async {
    final e = await enrolled();
    e.fake.online = false;
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.setup);
  });

  test('refresh recomputes without calling the server', () async {
    final e = await enrolled();
    await on(at, e.app.start);
    final requests = e.fake.requests.length;
    final id = await e.sessions.startSession(
      index: 0,
      localDate: LocalDate.fromDateTime(at),
      startedAt: at.toUtc(),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await e.sessions.finishSession(id, endedAt: at.toUtc(), completed: true);
    await on(at, e.app.refresh);
    expect(e.app.state, isA<DoneToday>());
    expect(e.app.screen, AppScreen.home);
    expect(e.fake.requests.length, requests);
  });

  test(
    'local data is deleted 7 days after the protocol ends and all is sent',
    () async {
      final e = await enrolled();
      for (var i = 0; i <= 15; i++) {
        final id = await e.sessions.startSession(
          index: i,
          localDate: LocalDate(2027, 1, 1).addDays(i),
          startedAt: DateTime.utc(2027, 1, 1 + i, 7),
          tzOffsetMinutes: 180,
          gapDays: i == 0 ? null : 1,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          id,
          endedAt: DateTime.utc(2027, 1, 1 + i, 7, 10),
          completed: true,
        );
      }
      await on(
        DateTime(2027, 1, 20, 10),
        e.app.start,
      ); // son oturum 16 Ocak: 4 gün
      expect(e.app.screen, AppScreen.thanks);
      expect(await e.sessions.records(), hasLength(16));
      expect(e.fake.sessions, hasLength(16));
      await on(DateTime(2027, 1, 23, 10), e.app.start); // 7 gün
      expect(await e.sessions.records(), isEmpty);
      expect(e.app.state, isA<Finished>());
    },
  );

  test('local data is kept while something is unsent', () async {
    final e = await enrolled();
    for (var i = 0; i <= 15; i++) {
      final id = await e.sessions.startSession(
        index: i,
        localDate: LocalDate(2027, 1, 1).addDays(i),
        startedAt: DateTime.utc(2027, 1, 1 + i, 7),
        tzOffsetMinutes: 180,
        gapDays: i == 0 ? null : 1,
        appVersion: '0.1.0+1',
      );
      await e.sessions.finishSession(
        id,
        endedAt: DateTime.utc(2027, 1, 1 + i, 7, 10),
        completed: true,
      );
    }
    e.fake.online = false;
    await on(DateTime(2027, 2, 20, 10), e.app.start);
    expect(await e.sessions.records(), hasLength(16));
  });

  test('status parsing from server', () {
    expect(parseStatus('completed'), ParticipantStatus.completed);
  });
}
