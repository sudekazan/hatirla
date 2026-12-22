import 'dart:async';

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

  test('starts on the loading screen, not enroll', () async {
    final e = await AppEnv.create();
    expect(e.app.screen, AppScreen.loading);
  });

  test('local screen is shown before the server answers', () async {
    final e = await enrolled(
      FakeServer(history: {0, 1, 2}, session1Date: '2027-01-17')
        ..status = 'active',
    );
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.home);
    final fresh = AppController(
      sessions: e.sessions,
      settings: e.settings,
      tokens: e.tokens,
      api: e.api,
      uploader: e.uploader,
      reminders: e.reminders,
    );
    e.fake.hold = Completer<void>();
    final started = on(at, fresh.start);
    await pumpEventQueue(times: 50);
    expect(fresh.screen, AppScreen.home);
    e.fake.hold!.complete();
    await started;
    expect(fresh.screen, AppScreen.home);
  });

  test('a plugin failure on start still shows the right screen', () async {
    final e = await enrolled();
    final app = AppController(
      sessions: e.sessions,
      settings: e.settings,
      tokens: e.tokens,
      api: e.api,
      uploader: e.uploader,
      reminders: _ThrowingReminders(),
    );
    await on(at, app.start);
    expect(app.screen, AppScreen.setup);
  });

  test('reinstall with a leftover keychain token starts at enroll', () async {
    final e = await AppEnv.create();
    await e.tokens.write('old-token'); // iOS anahtar zinciri silinmeden kalmış
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.enroll);
    expect(await e.tokens.read(), isNull);
    expect(e.fake.requests, isEmpty);
  });

  test('enroll with server history asks notification permission', () async {
    final e = await enrolled(
      FakeServer(history: {0, 1, 2}, session1Date: '2027-01-17')
        ..status = 'active',
    );
    await on(at, e.app.afterEnroll);
    expect(e.app.screen, AppScreen.home);
    expect(e.reminders.permissionRequests, 1);
  });

  test('fresh enroll leaves the permission question to setup', () async {
    final e = await enrolled();
    await on(at, e.app.afterEnroll);
    expect(e.app.screen, AppScreen.setup);
    expect(e.reminders.permissionRequests, 0);
  });

  test('reset enrollment clears this phone when everything is sent', () async {
    final e = await enrolled();
    await on(at, e.app.start);
    e.fake.revokedTokens.addAll(e.fake.tokens);
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.revoked);
    expect(await on(at, e.app.resetEnrollment), isTrue);
    expect(e.app.screen, AppScreen.enroll);
    expect(await e.tokens.read(), isNull);
    expect(await e.settings.getDeviceRevoked(), isFalse);
    expect(await e.settings.getPinHash(), isNull);
    expect(await e.sessions.records(), isEmpty);
    // Aynı telefon yeniden kaydolabilir; ilk açılış silmesi tekrar çalışmaz.
    expect(await e.enroller.enroll('K7M4QX'), isNull);
    await on(at, e.app.start);
    expect(e.app.screen, AppScreen.setup);
  });

  test('reset enrollment is refused while a session is unsent', () async {
    final e = await enrolled();
    await on(at, e.app.start);
    final id = await e.sessions.startSession(
      index: 0,
      localDate: LocalDate.fromDateTime(at),
      startedAt: at.toUtc(),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await e.sessions.finishSession(id, endedAt: at.toUtc(), completed: true);
    e.fake.online = false;
    expect(await on(at, e.app.resetEnrollment), isFalse);
    expect(await e.tokens.read(), isNotNull);
    expect(await e.sessions.records(), hasLength(1));
  });

  Future<String> done(AppEnv e, int index, LocalDate day) async {
    final id = await e.sessions.startSession(
      index: index,
      localDate: day,
      startedAt: DateTime.utc(day.year, day.month, day.day, 7),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await e.sessions.finishSession(
      id,
      endedAt: DateTime.utc(day.year, day.month, day.day, 7, 10),
      completed: true,
    );
    return id;
  }

  test('offline participant expires after day 21', () async {
    final e = await enrolled();
    e.fake.online = false;
    await done(e, 0, LocalDate(2027, 1, 5));
    await done(e, 1, LocalDate(2027, 1, 6));
    expect(await e.settings.getSession1Date(), isNull);
    await on(DateTime(2027, 1, 26, 10), e.app.refresh);
    expect(e.app.state, isA<StartSession>());
    await on(DateTime(2027, 1, 27, 10), e.app.refresh);
    expect(e.app.state, isA<Expired>());
  });

  test('open session is not finalized on refresh after midnight', () async {
    final e = await enrolled();
    e.fake.online = false;
    await done(e, 0, LocalDate(2027, 1, 9));
    final id = await e.sessions.startSession(
      index: 1,
      localDate: LocalDate(2027, 1, 10),
      startedAt: DateTime(2027, 1, 10, 23, 50).toUtc(),
      tzOffsetMinutes: 180,
      gapDays: 1,
      appVersion: '0.1.0+1',
    );
    e.app.sessionOpened(id);
    expect(e.app.activeSessionId, id);
    await on(DateTime(2027, 1, 11, 0, 5), e.app.refresh);
    var rec = (await e.sessions.records()).firstWhere((r) => r.id == id);
    expect(rec.finalized, isFalse);
    expect((await e.sessions.syncSummary()).pending, 1);

    e.app.sessionClosed(id);
    expect(e.app.activeSessionId, isNull);
    await on(DateTime(2027, 1, 11, 0, 6), e.app.refresh);
    rec = (await e.sessions.records()).firstWhere((r) => r.id == id);
    expect((rec.completed, rec.finalized), (false, true));
  });

  test('status parsing from server', () {
    expect(parseStatus('completed'), ParticipantStatus.completed);
  });
}

class _ThrowingReminders implements ReminderScheduler {
  @override
  Future<void> reschedule() async => throw StateError('eklenti yok');
  @override
  Future<bool> requestPermission() async => throw StateError('eklenti yok');
}
