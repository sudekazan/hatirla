import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app_controller.dart';
import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../core/local_date.dart';
import '../core/time.dart';
import '../protocol/protocol.dart';
import 'session_flow.dart';
import 'widgets.dart';

/// Ekranı açık tutar; eklenti yoksa (testler) sessizce geçer.
Future<void> keepScreenOnWithWakelock(bool on) async {
  try {
    await WakelockPlus.toggle(enable: on);
  } on Object {
    // Ekran kilidi açılamazsa oturum yine sürer.
  }
}

/// Teşekkür ekranı bu kadar sonra kapanır.
const Duration thanksShownFor = Duration(seconds: 5);

/// Günlük (ya da kapanış) oturumunu adım adım yürütür.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.app,
    required this.start,
    required this.cues,
    this.dailyTasks = const [],
    this.closingTasks = const [],
    this.keepScreenOn = keepScreenOnWithWakelock,
  });

  final AppController app;

  /// `StartSession` ya da `ResumeSession`.
  final ProtocolState start;
  final CuePlayer cues;
  final List<TaskStep> dailyTasks;
  final List<TaskStep> closingTasks;
  final Future<void> Function(bool on) keepScreenOn;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen>
    with WidgetsBindingObserver {
  String? _id;
  List<SessionStep> _steps = const [];
  int _step = 0;
  bool _sleepAnswered = false;
  bool _finishing = false;
  Timer? _closeTimer;

  AppController get app => widget.app;
  SessionStep? get _current => _step < _steps.length ? _steps[_step] : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.keepScreenOn(true);
    _begin();
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.keepScreenOn(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final step = _current;
      if (step is RunTask) step.step.onInterrupted();
    }
  }

  Future<void> _begin() async {
    final start = widget.start;
    final String id;
    final int index;
    switch (start) {
      case StartSession():
        final now = clock.now();
        final pending = await app.settings.getPendingDailyTime();
        id = await app.sessions.startSession(
          index: start.index,
          localDate: LocalDate.fromDateTime(now),
          startedAt: now.toUtc(),
          tzOffsetMinutes: tzOffsetMinutes(now),
          gapDays: start.gapDays,
          appVersion: app.api.appVersion,
          dailyTime: pending,
        );
        if (pending != null) {
          await app.settings.setDailyTime(pending);
          await app.settings.setPendingDailyTime(null);
        }
        index = start.index;
      case ResumeSession():
        id = start.id;
        index = start.index;
      default:
        throw ArgumentError.value(start, 'start', 'Oturum başlatılamaz');
    }
    final p = await app.sessions.progress(id);
    if (!mounted) return;
    setState(() {
      _id = id;
      _sleepAnswered = p.sleep != null;
      _steps = stepsFor(
        index,
        answered: p.sleep != null && p.fatigue != null,
        finishedTasks: p.finishedTasks,
        dailyTasks: widget.dailyTasks,
        closingTasks: widget.closingTasks,
      );
      _step = 0;
    });
    _enter();
  }

  void _enter() {
    switch (_current) {
      case PreQuestions():
        widget.cues.play(_sleepAnswered ? Cue.qFatigue : Cue.qSleep);
      case EndQuestion():
        widget.cues.play(Cue.qAlone);
      case Thanks(:final cue):
        widget.cues.play(cue);
        _finish();
      case RunTask() || null:
        break;
    }
  }

  void _next() {
    setState(() => _step++);
    _enter();
  }

  Future<void> _answerSleep(int v) async {
    await app.sessions.setAnswers(_id!, sleep: v);
    setState(() => _sleepAnswered = true);
    widget.cues.play(Cue.qFatigue);
  }

  Future<void> _answerFatigue(int v) async {
    await app.sessions.setAnswers(_id!, fatigue: v);
    _next();
  }

  Future<void> _answerAlone(bool v) async {
    await app.sessions.setAnswers(_id!, alone: v);
    _next();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await app.sessions.finishSession(
      _id!,
      endedAt: clock.now().toUtc(),
      completed: true,
    );
    await app.uploader.runOnce();
    await app.reminders.reschedule();
    await app.refresh();
    if (!mounted) return;
    _closeTimer = Timer(thanksShownFor, () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final step = _current;
    final Widget body = switch (step) {
      null => const Center(child: CircularProgressIndicator()),
      PreQuestions() => _Question(
        icon: _sleepAnswered ? Icons.battery_3_bar : Icons.bedtime,
        onReplay: () =>
            widget.cues.play(_sleepAnswered ? Cue.qFatigue : Cue.qSleep),
        child: FaceScale(
          key: ValueKey(_sleepAnswered),
          happyIsHigh: !_sleepAnswered,
          onSelected: _sleepAnswered ? _answerFatigue : _answerSleep,
        ),
      ),
      RunTask(step: final task) => task.build(
        TaskStepContext(
          store: app.sessions,
          sessionId: _id!,
          cues: widget.cues,
          done: _next,
        ),
      ),
      EndQuestion() => _Question(
        icon: Icons.groups,
        onReplay: () => widget.cues.play(Cue.qAlone),
        child: BigIconChoice(onSelected: _answerAlone),
      ),
      Thanks() => Center(
        child: Icon(
          Icons.check_circle,
          size: 200,
          color: Theme.of(context).colorScheme.primary,
          semanticLabel: 'Teşekkürler',
        ),
      ),
    };
    return PopScope(
      canPop: step is Thanks,
      child: Scaffold(body: SafeArea(child: body)),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.icon,
    required this.onReplay,
    required this.child,
  });

  final IconData icon;
  final VoidCallback onReplay;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Icon(icon, size: 120, color: Theme.of(context).colorScheme.primary),
        const Spacer(),
        child,
        const Spacer(),
        SizedBox(
          height: 80,
          child: OutlinedButton(
            onPressed: onReplay,
            child: const Icon(
              Icons.volume_up,
              size: 48,
              semanticLabel: 'Tekrar dinle',
            ),
          ),
        ),
      ],
    ),
  );
}
