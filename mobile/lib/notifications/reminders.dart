import '../core/local_date.dart';
import '../protocol/protocol.dart';

enum ReminderKind { first, second }

class Reminder {
  const Reminder(this.id, this.at, this.kind);

  final int id;

  /// Yerel saat.
  final DateTime at;
  final ReminderKind kind;

  @override
  String toString() => 'Reminder($id, $at, ${kind.name})';
}

/// İkinci hatırlatma ilkinden bu kadar sonradır.
const Duration secondReminderAfter = Duration(hours: 2);

/// Bugünden başlayarak kurulacak hatırlatmalar (karar 12).
List<Reminder> planReminders({
  required DateTime now,
  required String dailyTime,
  required bool doneToday,
  required LocalDate? lastDay,
  int horizonDays = maxProtocolDays,
}) {
  final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(dailyTime);
  if (m == null) throw FormatException('Geçersiz saat', dailyTime);
  final hour = int.parse(m[1]!);
  final minute = int.parse(m[2]!);
  final today = LocalDate.fromDateTime(now);
  final out = <Reminder>[];
  for (var n = 0; n < horizonDays; n++) {
    final day = today.addDays(n);
    if (lastDay != null && day > lastDay) break;
    if (n == 0 && doneToday) continue;
    final first = DateTime(day.year, day.month, day.day, hour, minute);
    final second = DateTime(day.year, day.month, day.day, hour + 2, minute);
    final candidates = [
      (first, ReminderKind.first),
      // Gece yarısını geçen ikinci hatırlatma kurulmaz.
      if (LocalDate.fromDateTime(second) == day) (second, ReminderKind.second),
    ];
    for (final (at, kind) in candidates) {
      if (!at.isAfter(now)) continue;
      out.add(
        Reminder(n * 2 + (kind == ReminderKind.second ? 1 : 0), at, kind),
      );
    }
  }
  return out;
}

/// Hatırlatmaların kurulacağı son gün; `null` ise yalnızca ufuk sınırlar.
LocalDate? reminderLastDay(
  ProtocolState s,
  LocalDate? session1Date,
  LocalDate today, {
  bool closingPending = false,
}) {
  switch (s) {
    case Finished() || Expired() || Withdrawn():
      return today.addDays(-1);
    case StartSession(index: closingSession) ||
        ResumeSession(index: closingSession):
      return today.addDays(7);
    default:
      if (closingPending) return today.addDays(7);
      return session1Date?.addDays(maxProtocolDays - 1);
  }
}
