import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../audio/cue_player.dart';
import '../calibration/calibration_screen.dart';
import '../calibration/frame_stats.dart';
import '../core/local_date.dart';
import '../core/screen_awake.dart';
import '../core/time.dart';
import '../protocol/protocol.dart';
import '../rt/rt_clock.dart';

/// [now]'dan sonraki ilk 5 dakikanın katı.
TimeOfDay nextFiveMinutes(DateTime now) {
  final m = ((now.hour * 60 + now.minute) ~/ 5 + 1) * 5 % (24 * 60);
  return TimeOfDay(hour: m ~/ 60, minute: m % 60);
}

String formatHm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Future<List<double>> _defaultMeasure() =>
    measureFrameIntervals(const Duration(seconds: 2));

/// Oturum 0: araştırmacının yanında bildirim izni, günlük saat ve kalibrasyon.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.app,
    required this.cues,
    required this.rt,
    required this.requestNotifications,
    this.measure = _defaultMeasure,
    this.keepScreenOn = keepScreenOnWithWakelock,
  });

  final AppController app;
  final CuePlayer cues;
  final RtClock rt;
  final Future<bool> Function() requestNotifications;
  final Future<List<double>> Function() measure;

  /// Kurulum ve kalibrasyon boyunca ekran kapanmaz.
  final Future<void> Function(bool on) keepScreenOn;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late TimeOfDay _time = nextFiveMinutes(clock.now());
  bool? _notifications;
  String? _sessionId;
  bool _restarted = false;
  bool _busy = false;

  AppController get app => widget.app;

  @override
  void initState() {
    super.initState();
    widget.keepScreenOn(true);
  }

  @override
  void dispose() {
    widget.keepScreenOn(false);
    super.dispose();
  }

  Future<void> _askNotifications() async {
    final ok = await widget.requestNotifications();
    if (mounted) setState(() => _notifications = ok);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _calibrate() async {
    if (_busy) return;
    _busy = true;
    final state = app.state;
    final String id;
    if (state is ResumeSession && state.index == 0) {
      id = state.id;
      _restarted = true;
    } else {
      final now = clock.now();
      id = await app.sessions.startSession(
        index: 0,
        localDate: LocalDate.fromDateTime(now),
        startedAt: now.toUtc(),
        tzOffsetMinutes: tzOffsetMinutes(now),
        gapDays: null,
        appVersion: app.api.appVersion,
        dailyTime: formatHm(_time),
      );
    }
    if (mounted) setState(() => _sessionId = id);
  }

  Future<void> _finish() async {
    final dailyTime = formatHm(_time);
    await app.sessions.finishSession(
      _sessionId!,
      endedAt: clock.now().toUtc(),
      completed: true,
    );
    await app.settings.setDailyTime(dailyTime);
    // Oturum 0 gönderilene kadar sunucudaki boş saat bunu ezmesin.
    await app.settings.setPendingDailyTime(dailyTime);
    await app.uploader.runOnce();
    await app.reminders.reschedule();
    await app.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final id = _sessionId;
    if (id != null) {
      return CalibrationScreen(
        store: app.sessions,
        sessionId: id,
        cues: widget.cues,
        rt: widget.rt,
        measure: widget.measure,
        restarted: _restarted,
        onDone: _finish,
      );
    }
    const big = TextStyle(fontSize: 20);
    return Scaffold(
      appBar: AppBar(title: const Text('Kurulum (oturum 0)')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('1. Bildirim izni', style: big),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: OutlinedButton.icon(
                  key: const Key('notify'),
                  onPressed: _askNotifications,
                  icon: Icon(switch (_notifications) {
                    true => Icons.notifications_active,
                    false => Icons.notifications_off,
                    null => Icons.notifications,
                  }),
                  label: Text(switch (_notifications) {
                    true => 'Bildirim izni verildi',
                    false => 'İzin verilmedi (ayarlardan açın)',
                    null => 'Bildirim izni iste',
                  }, style: big),
                ),
              ),
              const SizedBox(height: 32),
              const Text('2. Günlük hatırlatma saati', style: big),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: OutlinedButton.icon(
                  key: const Key('pick-time'),
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(
                    formatHm(_time),
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                '3. Kalibrasyon: telefonu katılımcıya verin.',
                style: big,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: FilledButton(
                  key: const Key('calibrate'),
                  onPressed: _calibrate,
                  child: const Text('Kalibrasyonu başlat', style: big),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
