import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/notifications/reminder_scheduler.dart';
import 'package:hatirla/notifications/reminders.dart';

import '../support/test_db.dart';

void main() {
  test('offline participant reminders stop after day 21', () async {
    final db = await openTestDb();
    final sessions = SessionStore(db);
    final settings = SettingsStore(db);
    await settings.setDailyTime('09:30');
    for (final (i, day) in [(0, 5), (1, 6)]) {
      final id = await sessions.startSession(
        index: i,
        localDate: LocalDate(2027, 1, day),
        startedAt: DateTime.utc(2027, 1, day, 7),
        tzOffsetMinutes: 180,
        gapDays: null,
        appVersion: '0.1.0+1',
      );
      await sessions.finishSession(
        id,
        endedAt: DateTime.utc(2027, 1, day, 7, 10),
        completed: true,
      );
    }
    expect(await settings.getSession1Date(), isNull);

    final scheduler = LocalNotificationScheduler(
      sessions: sessions,
      settings: settings,
    );
    final plan = await withClock(
      Clock.fixed(DateTime(2027, 1, 20, 10)),
      scheduler.plan,
    );
    expect(plan, isNotEmpty);
    final last = plan.map((r) => r.at).reduce((a, b) => a.isAfter(b) ? a : b);
    expect(
      LocalDate.fromDateTime(last) <= LocalDate(2027, 1, 26),
      isTrue,
      reason: 'son hatırlatma $last',
    );
  });

  test('revoked device gets no reminders', () async {
    final db = await openTestDb();
    final sessions = SessionStore(db);
    final settings = SettingsStore(db);
    await settings.setDailyTime('09:30');
    final id = await sessions.startSession(
      index: 0,
      localDate: LocalDate(2027, 1, 5),
      startedAt: DateTime.utc(2027, 1, 5, 7),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    await sessions.finishSession(
      id,
      endedAt: DateTime.utc(2027, 1, 5, 7, 10),
      completed: true,
    );
    final scheduler = LocalNotificationScheduler(
      sessions: sessions,
      settings: settings,
    );
    Future<List<Reminder>> planNow() =>
        withClock(Clock.fixed(DateTime(2027, 1, 6, 10)), scheduler.plan);

    expect(await planNow(), isNotEmpty);
    await settings.setDeviceRevoked(true);
    expect(await planNow(), isEmpty);
  });
}
