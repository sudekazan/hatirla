import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../core/full_screen.dart';
import '../data/models.dart';
import '../data/session_store.dart';
import '../rt/rt_clock.dart';
import '../stimuli/stimuli.dart';
import 'response_pad.dart';

/// Uyaran çıktıktan sonra yanıt için en uzun süre (tasarım Bölüm 8.2, 8.3).
const int responseTimeoutMs = 3000;

/// Dokunulan düğmenin vurgulandığı süre (tasarım Bölüm 8.0).
const int pressHighlightMs = 150;

/// Denemelerin yazıldığı yer: oturum kaydı ya da (zamanlama denemesinde) bellek.
abstract class TrialSink {
  Future<void> startRun({required bool restarted});
  Future<void> addTrial(TrialRecord t);
  Future<void> endRun({required bool interrupted});
}

/// Denemeleri oturumun görev kaydına yazar.
class StoreTrialSink implements TrialSink {
  StoreTrialSink(this.store, this.sessionId, this.task, this.setId);

  final SessionStore store;
  final String sessionId;
  final String task;
  final String setId;
  int? _runId;

  @override
  Future<void> startRun({required bool restarted}) async {
    _runId = await store.startTaskRun(
      sessionId,
      task: task,
      setId: setId,
      startedAt: clock.now().toUtc(),
      restarted: restarted,
    );
  }

  @override
  Future<void> addTrial(TrialRecord t) => store.addTrial(_runId!, t);

  @override
  Future<void> endRun({required bool interrupted}) => store.endTaskRun(
    _runId!,
    endedAt: clock.now().toUtc(),
    interrupted: interrupted,
  );
}

/// Bellekteki bir görev kaydı.
class MemoryRun {
  MemoryRun({required this.restarted});

  final bool restarted;
  final List<TrialRecord> trials = [];

  /// Kayıt kapanmadıysa `null`.
  bool? interrupted;
}

/// Denemeleri bellekte tutar (testler ve zamanlama denemesi).
class MemoryTrialSink implements TrialSink {
  final List<MemoryRun> runs = [];

  @override
  Future<void> startRun({required bool restarted}) async =>
      runs.add(MemoryRun(restarted: restarted));

  @override
  Future<void> addTrial(TrialRecord t) async => runs.last.trials.add(t);

  @override
  Future<void> endRun({required bool interrupted}) async =>
      runs.last.interrupted = interrupted;
}

/// İki düğmeli görevin bir denemesi.
class TwoChoiceTrial {
  const TwoChoiceTrial({
    required this.correct,
    required this.before,
    required this.fixation,
    required this.after,
    required this.stimulus,
  });

  /// Doğru yanıt tarafı.
  final Side correct;

  /// Uyarandan önceki süre: boş ekran ya da ([fixation] ise) "+" işareti.
  final Duration before;
  final bool fixation;

  /// Yanıttan (ya da zaman aşımından) sonraki boş ekran süresi.
  final Duration after;

  /// Kayda yazılan uyaran (uyaran dosyasındaki biçim).
  final Map<String, Object?> stimulus;
}

enum _Stage { intro, running, done }

/// Oklu dikkat ve seçimli tepkinin ortak motoru (tasarım Bölüm 7.3, 8.0, 9).
///
/// Giriş ekranı → ısınma denemeleri → test denemeleri → [onDone]. Görev
/// sürerken [interruptions] artarsa kayıt kesilmiş olarak kapanır; görev bir
/// kez baştan başlatılabilir, ikinci kesintide bırakılır.
class TwoChoiceTaskView extends StatefulWidget {
  const TwoChoiceTaskView({
    super.key,
    required this.warmup,
    required this.trials,
    required this.warmupPhase,
    required this.trialPhase,
    required this.stimulus,
    required this.sink,
    required this.rt,
    required this.cues,
    required this.intro,
    required this.introIcon,
    required this.priorAttempts,
    required this.onDone,
    this.interruptions,
    this.showTrialNumber = false,
    this.fullScreen = setTaskFullScreen,
  });

  final List<TwoChoiceTrial> warmup;
  final List<TwoChoiceTrial> trials;
  final String warmupPhase;
  final String trialPhase;
  final Widget Function(TwoChoiceTrial t) stimulus;
  final TrialSink sink;
  final RtClock rt;
  final CuePlayer cues;
  final Cue intro;
  final IconData introIcon;

  /// Bu oturumda bu görev için daha önce açılmış kayıt sayısı.
  final int priorAttempts;
  final VoidCallback onDone;
  final ValueListenable<int>? interruptions;

  /// Zamanlama denemesinde deneme numarası köşede büyük yazılır.
  final bool showTrialNumber;

  /// Denemeler sürerken tam ekran (sistem çubukları gizli).
  final Future<void> Function(bool on) fullScreen;

  @override
  State<TwoChoiceTaskView> createState() => _TwoChoiceTaskViewState();
}

class _TwoChoiceTaskViewState extends State<TwoChoiceTaskView> {
  // Üst ekran yeniden çizilse de aynı kayıt kullanılır.
  late final TrialSink _sink = widget.sink;
  late final List<TwoChoiceTrial> _all = [...widget.warmup, ...widget.trials];
  late int _attempts = widget.priorAttempts;

  _Stage _stage = _Stage.intro;
  bool _starting = false;
  int _trial = 0;
  bool _fixation = false;
  bool _stimulus = false;
  bool _responded = true;
  double? _onset;
  Side? _highlight;
  Timer? _timer;
  Timer? _timeout;
  Timer? _highlightTimer;
  Future<void> _writes = Future.value();
  bool _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    widget.interruptions?.addListener(_onInterrupted);
    widget.cues.play(widget.intro);
  }

  @override
  void dispose() {
    widget.interruptions?.removeListener(_onInterrupted);
    _cancelTimers();
    _setFullScreen(false);
    super.dispose();
  }

  void _setFullScreen(bool on) {
    if (_isFullScreen == on) return;
    _isFullScreen = on;
    unawaited(widget.fullScreen(on));
  }

  void _cancelTimers() {
    _timer?.cancel();
    _timeout?.cancel();
    _highlightTimer?.cancel();
  }

  Future<void> _start() async {
    if (_stage != _Stage.intro || _starting) return;
    _starting = true;
    unawaited(widget.cues.stop());
    final restarted = _attempts > 0;
    _attempts++;
    await _sink.startRun(restarted: restarted);
    if (!mounted) return;
    _starting = false;
    _writes = Future.value();
    _setFullScreen(true);
    setState(() {
      _stage = _Stage.running;
      _trial = 0;
    });
    _beginTrial();
  }

  void _beginTrial() {
    final t = _all[_trial];
    setState(() {
      _fixation = t.fixation;
      _stimulus = false;
      _responded = false;
      _onset = null;
    });
    _timer = Timer(t.before, _showStimulus);
  }

  void _showStimulus() {
    if (!mounted || _stage != _Stage.running) return;
    setState(() {
      _fixation = false;
      _stimulus = true;
    });
    // Başlangıç zamanı: uyaranın çizildiği karenin hemen ardından (Bölüm 9).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stimulus || _responded) return;
      _onset = widget.rt.nowMs();
      _timeout = Timer(
        const Duration(milliseconds: responseTimeoutMs),
        _timedOut,
      );
    });
  }

  void _onDown(Side side, PointerDownEvent e) {
    final onset = _onset;
    if (_stage != _Stage.running || !_stimulus || onset == null || _responded) {
      return; // erken ya da ikinci dokunuş
    }
    final response = widget.rt.nowMs();
    _responded = true;
    _timeout?.cancel();
    final t = _all[_trial];
    _record(
      TrialRecord(
        index: _trial,
        phase: _phaseOf(_trial),
        stimulus: t.stimulus,
        response: {'side': side.json},
        correct: side == t.correct,
        onsetMs: onset,
        responseMs: response,
        rtMs: response - onset,
        rawEventMs: e.timeStamp.inMicroseconds / 1000,
      ),
    );
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: pressHighlightMs), () {
      if (mounted) setState(() => _highlight = null);
    });
    setState(() {
      _stimulus = false;
      _highlight = side;
    });
    _afterTrial();
  }

  void _timedOut() {
    final onset = _onset;
    if (!mounted || _responded || onset == null) return;
    _responded = true;
    final t = _all[_trial];
    _record(
      TrialRecord(
        index: _trial,
        phase: _phaseOf(_trial),
        stimulus: t.stimulus,
        correct: false,
        onsetMs: onset,
        timedOut: true,
      ),
    );
    setState(() => _stimulus = false);
    _afterTrial();
  }

  String _phaseOf(int i) =>
      i < widget.warmup.length ? widget.warmupPhase : widget.trialPhase;

  /// Denemeler sırayla yazılır; zamanlama yazmayı beklemez.
  void _record(TrialRecord t) {
    _writes = _writes.then((_) => _sink.addTrial(t));
  }

  void _afterTrial() {
    final after = _all[_trial].after;
    _trial++;
    if (_trial >= _all.length) {
      _finish();
    } else if (after == Duration.zero) {
      _beginTrial();
    } else {
      _timer = Timer(after, () {
        if (mounted && _stage == _Stage.running) _beginTrial();
      });
    }
  }

  Future<void> _finish() async {
    setState(() => _stage = _Stage.done);
    _setFullScreen(false);
    await _writes;
    await _sink.endRun(interrupted: false);
    if (mounted) widget.onDone();
  }

  Future<void> _onInterrupted() async {
    if (_stage != _Stage.running) return;
    _cancelTimers();
    _setFullScreen(false);
    setState(() {
      _stage = _Stage.done;
      _stimulus = false;
      _fixation = false;
      _highlight = null;
      _responded = true;
      _onset = null;
    });
    await _writes;
    await _sink.endRun(interrupted: true);
    if (!mounted) return;
    if (_attempts >= maxTaskAttempts) {
      widget.onDone();
      return;
    }
    setState(() => _stage = _Stage.intro);
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.intro => _Intro(
      icon: widget.introIcon,
      onReplay: () => widget.cues.play(widget.intro),
      onStart: _start,
    ),
    _Stage.running || _Stage.done => Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _area(context)),
              if (widget.showTrialNumber && _stage == _Stage.running)
                Positioned(
                  top: 8,
                  left: 12,
                  child: Text(
                    '${_trial + 1}',
                    key: const Key('trial-number'),
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
        ResponsePad(onDown: _onDown, highlighted: _highlight),
      ],
    ),
  };

  Widget _area(BuildContext context) {
    if (_stimulus) return widget.stimulus(_all[_trial]);
    if (_fixation) {
      return Center(
        child: Text(
          '+',
          key: const Key('fixation'),
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 72,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      );
    }
    return const SizedBox.expand();
  }
}

/// Görev giriş ekranı: simge, tekrar dinle ve büyük Başla düğmesi.
class _Intro extends StatelessWidget {
  const _Intro({
    required this.icon,
    required this.onReplay,
    required this.onStart,
  });

  final IconData icon;
  final VoidCallback onReplay;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 120, color: Theme.of(context).colorScheme.onSurface),
        const SizedBox(height: 24),
        SizedBox(
          width: 72,
          height: 72,
          child: IconButton.outlined(
            key: const Key('task-replay'),
            onPressed: onReplay,
            icon: const Icon(
              Icons.volume_up,
              size: 40,
              semanticLabel: 'Tekrar dinle',
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 160,
          height: 160,
          child: FilledButton(
            key: const Key('task-start'),
            onPressed: onStart,
            style: FilledButton.styleFrom(shape: const CircleBorder()),
            child: const Icon(
              Icons.play_arrow_rounded,
              size: 110,
              semanticLabel: 'Başla',
            ),
          ),
        ),
      ],
    ),
  );
}
