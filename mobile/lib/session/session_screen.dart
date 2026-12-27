import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../core/local_date.dart';
import '../core/screen_awake.dart';
import '../core/time.dart';
import '../protocol/protocol.dart';
import '../rt/rt_clock.dart';
import 'session_flow.dart';
import 'widgets.dart';

/// Yeni soru bu sürede belirir ve bu sürede dokunuş almaz (çift dokunmaya karşı).
const Duration inputSettle = Duration(milliseconds: 400);

/// Teşekkür ekranı bu kadar sonra kapanır.
const Duration thanksShownFor = Duration(seconds: 5);

/// Günlük (ya da kapanış) oturumunu adım adım yürütür.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.app,
    required this.start,
    required this.cues,
    required this.rt,
    this.tasksFor = _noTasks,
    this.keepScreenOn = keepScreenOnWithWakelock,
  });

  final AppController app;

  /// `StartSession` ya da `ResumeSession`.
  final ProtocolState start;
  final CuePlayer cues;
  final RtClock rt;

  /// Oturum numarasına göre görevler (sırasıyla).
  final List<TaskStep> Function(int index) tasksFor;
  final Future<void> Function(bool on) keepScreenOn;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

List<TaskStep> _noTasks(int index) => const [];

class _SessionScreenState extends State<SessionScreen>
    with WidgetsBindingObserver {
  String? _id;
  int _index = 0;
  Map<String, int> _attempts = const {};
  List<SessionStep> _steps = const [];
  int _step = 0;
  bool _sleepAnswered = false;
  bool _finishing = false;
  bool _answering = false;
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
    final id = _id;
    if (id != null) app.sessionClosed(id);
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
    app.sessionOpened(id);
    if (!mounted) {
      app.sessionClosed(id);
      return;
    }
    _id = id;
    // Uygulama görev sırasında kapanmışsa açık kalan kayıt kesilmiş sayılır.
    await app.sessions.closeOpenRuns(id, now: clock.now());
    final p = await app.sessions.progress(id);
    final attempts = await app.sessions.taskAttempts(id);
    if (!mounted) return;
    final tasks = widget.tasksFor(index);
    setState(() {
      _index = index;
      _attempts = attempts;
      _sleepAnswered = p.sleep != null;
      _steps = stepsFor(
        index,
        answered: p.sleep != null && p.fatigue != null,
        finishedTasks: p.finishedTasks,
        dailyTasks: tasks,
        closingTasks: tasks,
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

  /// [from] verilirse yalnızca hâlâ o adımdaysak ilerler (iki kez çağrılmaya karşı).
  void _next([int? from]) {
    if (!mounted || (from != null && from != _step)) return;
    setState(() => _step++);
    _enter();
  }

  /// Kayıt sürerken gelen ikinci dokunuşu yok sayar.
  Future<void> _answer(Future<void> Function() write, VoidCallback then) async {
    if (_answering) return;
    _answering = true;
    try {
      await write();
      if (mounted) then();
    } finally {
      _answering = false;
    }
  }

  Future<void> _answerSleep(int v) {
    final at = _step;
    return _answer(() => app.sessions.setAnswers(_id!, sleep: v), () {
      if (at != _step || _sleepAnswered) return;
      setState(() => _sleepAnswered = true);
      widget.cues.play(Cue.qFatigue);
    });
  }

  Future<void> _answerFatigue(int v) {
    final at = _step;
    return _answer(
      () => app.sessions.setAnswers(_id!, fatigue: v),
      () => _next(at),
    );
  }

  Future<void> _answerAlone(bool v) {
    final at = _step;
    return _answer(
      () => app.sessions.setAnswers(_id!, alone: v),
      () => _next(at),
    );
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
    final at = _step;
    final Widget body = switch (step) {
      null => const Center(child: CircularProgressIndicator()),
      PreQuestions() => _Question(
        icon: _sleepAnswered ? Icons.battery_3_bar : Icons.bedtime,
        onReplay: () =>
            widget.cues.play(_sleepAnswered ? Cue.qFatigue : Cue.qSleep),
        wide: true,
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
          sessionIndex: _index,
          cues: widget.cues,
          rt: widget.rt,
          priorAttempts: _attempts[task.task] ?? 0,
          done: () => _next(at),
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
      child: Scaffold(
        body: SafeArea(
          // Görev ekranlarının zamanlaması bozulmasın diye onlar sarılmaz.
          child: step is RunTask
              ? body
              : _FreshInput(
                  key: ValueKey((_step, _sleepAnswered)),
                  child: body,
                ),
        ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({
    required this.icon,
    required this.onReplay,
    required this.child,
    this.wide = false,
  });

  final IconData icon;
  final VoidCallback onReplay;
  final Widget child;

  /// [child] ekranın bütün genişliğini kullanır.
  final bool wide;

  static const _side = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Icon(icon, size: 120, color: Theme.of(context).colorScheme.primary),
        const Spacer(),
        Padding(padding: wide ? EdgeInsets.zero : _side, child: child),
        const Spacer(),
        Padding(
          padding: _side,
          child: SizedBox(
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
        ),
      ],
    ),
  );
}

/// Yeni ekranı [inputSettle] içinde belirtir; bu sırada dokunuşları almaz.
class _FreshInput extends StatefulWidget {
  const _FreshInput({super.key, required this.child});

  final Widget child;

  @override
  State<_FreshInput> createState() => _FreshInputState();
}

class _FreshInputState extends State<_FreshInput>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: inputSettle,
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => IgnorePointer(
      ignoring: _c.isAnimating,
      child: FadeTransition(opacity: _c, child: child),
    ),
    child: widget.child,
  );
}
