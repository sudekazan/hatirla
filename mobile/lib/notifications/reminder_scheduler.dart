/// Günlük hatırlatmaları yeniden kurar (gerçeği Görev 7'de).
abstract interface class ReminderScheduler {
  Future<void> reschedule();
}

class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<void> reschedule() async {}
}
