import 'package:clock/clock.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/local_date.dart';
import '../data/session_store.dart';
import '../data/settings_store.dart';
import '../protocol/protocol.dart';
import 'reminders.dart';

/// Günlük hatırlatmaları yeniden kurar (gerçeği Görev 7'de).
abstract interface class ReminderScheduler {
  Future<void> reschedule();

  /// Bildirim izni ister; verildiyse `true`.
  Future<bool> requestPermission();
}

class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<void> reschedule() async {}

  @override
  Future<bool> requestPermission() async => false;
}

/// Telefonun bildirimleriyle günlük hatırlatmaları kurar.
class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler({
    required this.sessions,
    required this.settings,
    FlutterLocalNotificationsPlugin? plugin,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final SessionStore sessions;
  final SettingsStore settings;
  final FlutterLocalNotificationsPlugin _plugin;

  static const _channelId = 'daily';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Günlük hatırlatma',
      channelDescription: 'Günlük görevlerin hatırlatması',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      // Saat dilimi okunamazsa UTC kalır; hatırlatmalar yine kurulur.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  /// Bildirim iznini ister (kurulumda araştırmacının yanında).
  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> reschedule() async {
    await _plugin.cancelAll();
    for (final r in await plan()) {
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'Hatırla',
        body: 'Bugünkü görevler sizi bekliyor.',
      );
    }
  }

  /// Şu an kurulması gereken hatırlatmalar (eklentiye dokunmaz).
  Future<List<Reminder>> plan() async {
    // İptal edilmiş telefon (katılımcı yeni telefona geçti) hatırlatma almaz.
    if (await settings.getDeviceRevoked()) return const [];
    final dailyTime =
        await settings.getPendingDailyTime() ?? await settings.getDailyTime();
    if (dailyTime == null) return const [];
    final now = clock.now();
    final today = LocalDate.fromDateTime(now);
    final local = await sessions.records();
    final server = await settings.getServerIndices();
    final session1Date = effectiveSession1Date(
      server: await settings.getSession1Date(),
      local: local,
    );
    final state = computeProtocolState(
      today: today,
      local: local,
      serverIndices: server,
      session1Date: session1Date,
      status: await settings.getStatus(),
    );
    final indices = {...local.map((s) => s.index), ...server};
    final closingPending =
        indices.contains(lastDailySession) && !indices.contains(closingSession);
    return planReminders(
      now: now,
      dailyTime: dailyTime,
      doneToday: state is DoneToday,
      lastDay: reminderLastDay(
        state,
        session1Date,
        today,
        closingPending: closingPending,
      ),
    );
  }
}
