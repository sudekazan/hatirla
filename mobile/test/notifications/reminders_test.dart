import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/notifications/reminders.dart';
import 'package:hatirla/protocol/protocol.dart';

void main() {
  test('two reminders per day from today', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 8),
      dailyTime: '09:30',
      doneToday: false,
      lastDay: LocalDate(2027, 1, 7),
    );
    expect(r.map((x) => (x.id, x.at)), [
      (0, DateTime(2027, 1, 6, 9, 30)),
      (1, DateTime(2027, 1, 6, 11, 30)),
      (2, DateTime(2027, 1, 7, 9, 30)),
      (3, DateTime(2027, 1, 7, 11, 30)),
    ]);
    expect(r.map((x) => x.kind), [
      ReminderKind.first,
      ReminderKind.second,
      ReminderKind.first,
      ReminderKind.second,
    ]);
  });

  test('done today skips today', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 8),
      dailyTime: '09:30',
      doneToday: true,
      lastDay: LocalDate(2027, 1, 7),
    );
    expect(r.map((x) => x.id), [2, 3]);
  });

  test('past times today are skipped', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 10),
      dailyTime: '09:30',
      doneToday: false,
      lastDay: LocalDate(2027, 1, 6),
    );
    expect(r.map((x) => (x.id, x.at)), [(1, DateTime(2027, 1, 6, 11, 30))]);
  });

  test('second reminder skipped when it crosses midnight', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 8),
      dailyTime: '22:30',
      doneToday: false,
      lastDay: LocalDate(2027, 1, 6),
    );
    expect(r.map((x) => x.kind), [ReminderKind.first]);
  });

  test('22:00 second reminder is also skipped', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 8),
      dailyTime: '22:00',
      doneToday: false,
      lastDay: LocalDate(2027, 1, 6),
    );
    expect(r.map((x) => x.at), [DateTime(2027, 1, 6, 22)]);
  });

  test('horizon limits days without a last day', () {
    final r = planReminders(
      now: DateTime(2027, 1, 6, 8),
      dailyTime: '09:30',
      doneToday: false,
      lastDay: null,
    );
    expect(r, hasLength(42));
    expect(r.last.at, DateTime(2027, 1, 26, 11, 30));
  });

  test('daylight saving day keeps the wall clock time', () {
    final r = planReminders(
      now: DateTime(2027, 3, 27, 8),
      dailyTime: '09:30',
      doneToday: true,
      lastDay: LocalDate(2027, 3, 29),
    );
    expect(r.map((x) => (x.at.day, x.at.hour, x.at.minute)).toList(), [
      (28, 9, 30),
      (28, 11, 30),
      (29, 9, 30),
      (29, 11, 30),
    ]);
  });

  test('finished protocol plans nothing', () {
    final today = LocalDate(2027, 1, 20);
    for (final s in const [Finished(), Expired(), Withdrawn()]) {
      final last = reminderLastDay(s, LocalDate(2027, 1, 6), today);
      expect(
        planReminders(
          now: DateTime(2027, 1, 20, 8),
          dailyTime: '09:30',
          doneToday: false,
          lastDay: last,
        ),
        isEmpty,
      );
    }
  });

  test('last day is session1Date + 20', () {
    expect(
      reminderLastDay(
        const StartSession(5, 1),
        LocalDate(2027, 1, 6),
        LocalDate(2027, 1, 10),
      ),
      LocalDate(2027, 1, 26),
    );
    expect(
      reminderLastDay(const NeedsSetup(), null, LocalDate(2027, 1, 10)),
      isNull,
    );
  });

  test('closing session keeps a week of reminders', () {
    final today = LocalDate(2027, 1, 30);
    expect(
      reminderLastDay(const StartSession(15, 3), LocalDate(2027, 1, 6), today),
      today.addDays(7),
    );
    expect(
      reminderLastDay(
        const DoneToday(),
        LocalDate(2027, 1, 6),
        LocalDate(2027, 1, 26),
        closingPending: true,
      ),
      LocalDate(2027, 2, 2),
    );
  });
}
