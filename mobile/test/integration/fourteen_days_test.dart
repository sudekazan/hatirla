import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/core/time.dart';
import 'package:hatirla/data/models.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/notifications/reminders.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:sqflite/sqflite.dart';

import '../support/app_env.dart';

/// Ocak 2027'nin [day]. günü, saat 10:00 (yerel).
DateTime jan(int day, [int hour = 10]) => DateTime(2027, 1, day, hour);

Future<T> on<T>(DateTime t, Future<T> Function() f) =>
    withClock(Clock.fixed(t), f);

/// Durum `StartSession`/`ResumeSession` iken bir günlük oturum yapar.
Future<void> doDailySession(
  AppController app,
  SessionStore s, {
  int trials = 5,
  bool finish = true,
}) async {
  final now = clock.now();
  final String id;
  switch (app.state) {
    case StartSession(:final index, :final gapDays):
      id = await s.startSession(
        index: index,
        localDate: LocalDate.fromDateTime(now),
        startedAt: now.toUtc(),
        tzOffsetMinutes: tzOffsetMinutes(now),
        gapDays: gapDays,
        appVersion: '0.1.0+1',
      );
    case ResumeSession(id: final existing):
      id = existing;
    case final other:
      fail('Oturum açılamaz: $other');
  }
  await s.setAnswers(id, sleep: 3, fatigue: 2);
  final run = await s.startTaskRun(
    id,
    task: 'choice_rt',
    setId: 's01',
    startedAt: now.toUtc(),
  );
  for (var i = 0; i < trials; i++) {
    await s.addTrial(
      run,
      TrialRecord(
        index: i,
        phase: 'test',
        stimulus: {'n': i},
        response: {'key': 'left'},
        correct: true,
        onsetMs: 1000.0 * i,
        responseMs: 1000.0 * i + 420,
        rtMs: 420,
        rawEventMs: 5000.0 + i,
      ),
    );
  }
  if (!finish) return;
  await s.endTaskRun(run, endedAt: now.toUtc());
  await s.setAnswers(id, alone: true);
  await s.finishSession(id, endedAt: clock.now().toUtc(), completed: true);
  await app.uploader.runOnce();
  await app.refresh();
}

/// Kayıt ve oturum 0 (kurulum) — [day] günü.
Future<AppEnv> enrollAndSetup(int day) async {
  final e = await AppEnv.create();
  e.fake.now = () => clock.now().toUtc();
  await on(jan(day, 9), () async {
    expect(await e.enroller.enroll('K7M4QX'), isNull);
    await e.app.start();
    expect(e.app.state, isA<NeedsSetup>());
    final now = clock.now();
    final id = await e.sessions.startSession(
      index: 0,
      localDate: LocalDate.fromDateTime(now),
      startedAt: now.toUtc(),
      tzOffsetMinutes: tzOffsetMinutes(now),
      gapDays: null,
      appVersion: '0.1.0+1',
      dailyTime: '09:30',
    );
    final run = await e.sessions.startTaskRun(
      id,
      task: 'calibration',
      setId: 'calibration-v1',
      startedAt: now.toUtc(),
    );
    for (var i = 0; i < 12; i++) {
      await e.sessions.addTrial(
        run,
        TrialRecord(
          index: i,
          phase: 'test',
          stimulus: {'wait_ms': 1500},
          response: {'tap': true},
          onsetMs: 100.0 * i,
          responseMs: 100.0 * i + 300,
          rtMs: 300,
          rawEventMs: 1.0 * i,
        ),
      );
    }
    await e.sessions.endTaskRun(run, endedAt: now.toUtc());
    await e.sessions.finishSession(id, endedAt: now.toUtc(), completed: true);
    await e.settings.setDailyTime('09:30');
    await e.app.uploader.runOnce();
    await e.app.refresh();
    expect(e.app.state, isA<DoneToday>());
  });
  return e;
}

Future<int> localTrialCount(Database db, String sessionId) async =>
    Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM trials JOIN task_runs ON task_runs.id = trials.run_id '
        'WHERE task_runs.session_id = ?',
        [sessionId],
      ),
    ) ??
    0;

int trialCount(Map<String, Object?> payload) => (payload['task_runs']! as List)
    .fold(0, (n, r) => n + ((r as Map)['trials'] as List).length);

void main() {
  test(
    'scenario A: 16 sessions reach the server exactly once with all trials',
    () async {
      final e = await enrollAndSetup(5);
      final app = e.app;

      Future<void> day(int d, {bool online = true, bool finish = true}) =>
          on(jan(d), () async {
            e.fake.online = online;
            await app.start();
            await doDailySession(app, e.sessions, finish: finish);
          });

      for (final d in [6, 7, 8]) {
        await day(d);
      }
      // 9 Ocak kaçırıldı.
      for (final d in [10, 11, 12]) {
        await day(d, online: false);
      }
      expect((await e.sessions.syncSummary()).pending, 3);
      await day(13); // açılışta 4–6 gönderilir
      expect((await e.sessions.syncSummary()).pending, 0);
      await day(14, finish: false); // oturum 8 yarım
      await on(jan(15), () async {
        await app.start();
        expect((app.state as StartSession).index, 9);
        await doDailySession(app, e.sessions);
      });
      for (var d = 16; d <= 20; d++) {
        await day(d);
      }
      await day(21); // oturum 15
      await on(jan(22), () async {
        await app.start();
        expect(app.state, isA<Finished>());
        expect(app.screen, AppScreen.thanks);
        final last = reminderLastDay(
          app.state,
          await e.settings.getSession1Date(),
          LocalDate.fromDateTime(clock.now()),
        );
        expect(
          planReminders(
            now: clock.now(),
            dailyTime: '09:30',
            doneToday: false,
            lastDay: last,
          ),
          isEmpty,
        );
      });

      Map<String, Object?> sessionByIndex(int i) =>
          e.fake.sessions.values.singleWhere((s) => s['session_index'] == i);

      expect(
        e.fake.sessions.values.map((s) => s['session_index']).toList()..sort(),
        List.generate(16, (i) => i),
      );
      for (final id in e.fake.sessions.keys) {
        expect(
          trialCount(e.fake.sessions[id]!),
          await localTrialCount(e.sessions.db, id),
          reason: id,
        ); // kayıp 0
      }
      expect(sessionByIndex(4)['gap_days'], 2); // 8 → 10 Ocak
      expect(sessionByIndex(8)['completed'], false); // yarım
      expect(sessionByIndex(8)['ended_at'], isNull);
      expect(sessionByIndex(9)['local_date'], '2027-01-15');
      expect(sessionByIndex(9)['gap_days'], 1);
      expect(sessionByIndex(15)['local_date'], '2027-01-21');
      expect((await e.sessions.syncSummary()).pending, 0);
      expect((await e.sessions.syncSummary()).failed, isEmpty);
      expect(e.fake.status, 'completed');
      expect(e.fake.session1Date, '2027-01-06');
    },
  );

  test('scenario B: day 22 expires and blocks new sessions', () async {
    final e = await enrollAndSetup(5);
    final app = e.app;
    for (final d in [6, 8, 10, 12, 14, 16, 18, 20, 23, 26]) {
      await on(jan(d), () async {
        await app.start();
        expect(app.state, isA<StartSession>(), reason: 'Ocak $d');
        await doDailySession(app, e.sessions);
        expect(app.state, isA<DoneToday>());
      });
    }
    final indices = (await e.sessions.records()).map((r) => r.index).toList();
    expect(indices.last, 10);
    await on(jan(27), () async {
      await app.start();
      expect(app.state, isA<Expired>());
      expect(app.screen, AppScreen.thanks);
      final last = reminderLastDay(
        app.state,
        await e.settings.getSession1Date(),
        LocalDate.fromDateTime(clock.now()),
      );
      expect(
        planReminders(
          now: clock.now(),
          dailyTime: '09:30',
          doneToday: false,
          lastDay: last,
        ),
        isEmpty,
      );
    });
    expect(e.fake.sessions, hasLength(11));
  });
}
