import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../data/models.dart';
import '../data/session_store.dart';
import '../rt/rt_clock.dart';
import 'frame_stats.dart';

/// Denemeler arası bekleme süreleri (karar 13).
const List<int> calibrationWaitsMs = [
  1500, 2700, 1200, 2100, 2900, 1000, 1800, 2400, 1300, 2600, 2000, 1600, //
];

/// Daire çıktıktan sonra yanıt için en uzun süre.
const int calibrationTimeoutMs = 3000;

const String calibrationTask = 'calibration';
const String calibrationSetId = 'calibration-v1';

Future<List<double>> _defaultMeasure() =>
    measureFrameIntervals(const Duration(seconds: 2));

enum _Stage { measuring, intro, trials, done }

/// Kare ölçümü ve 12 denemelik basit tepki süresi.
class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({
    super.key,
    required this.store,
    required this.sessionId,
    required this.cues,
    required this.rt,
    required this.onDone,
    this.measure = _defaultMeasure,
    this.restarted = false,
  });

  final SessionStore store;
  final String sessionId;
  final CuePlayer cues;
  final RtClock rt;
  final VoidCallback onDone;
  final Future<List<double>> Function() measure;

  /// Yarıda kalmış bir kalibrasyonun yeniden yapılması.
  final bool restarted;

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  _Stage _stage = _Stage.measuring;
  int? _runId;
  int _trial = 0;
  bool _circle = false;
  double? _onset;
  Timer? _wait;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _timeout?.cancel();
    super.dispose();
  }

  Future<void> _measure() async {
    final intervals = await widget.measure();
    if (intervals.isNotEmpty) {
      await widget.store.setCalibration(
        widget.sessionId,
        summarizeFrameIntervals(intervals),
      );
    }
    if (!mounted) return;
    setState(() => _stage = _Stage.intro);
    widget.cues.play(Cue.calibIntro);
  }

  Future<void> _start() async {
    if (_stage != _Stage.intro) return;
    setState(() => _stage = _Stage.trials);
    _runId = await widget.store.startTaskRun(
      widget.sessionId,
      task: calibrationTask,
      setId: calibrationSetId,
      startedAt: clock.now().toUtc(),
      restarted: widget.restarted,
    );
    if (mounted) _schedule();
  }

  void _schedule() {
    _wait = Timer(Duration(milliseconds: calibrationWaitsMs[_trial]), () {
      if (!mounted) return;
      setState(() => _circle = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_circle) return;
        _onset = widget.rt.nowMs();
        _timeout = Timer(
          const Duration(milliseconds: calibrationTimeoutMs),
          _timedOut,
        );
      });
    });
  }

  void _onPointerDown(PointerDownEvent e) {
    final onset = _onset;
    if (_stage != _Stage.trials || !_circle || onset == null) {
      return; // erken dokunuş
    }
    final response = widget.rt.nowMs();
    _record(
      TrialRecord(
        index: _trial,
        phase: 'test',
        stimulus: {'wait_ms': calibrationWaitsMs[_trial]},
        response: const {'tap': true},
        onsetMs: onset,
        responseMs: response,
        rtMs: response - onset,
        rawEventMs: e.timeStamp.inMicroseconds / 1000,
      ),
    );
  }

  void _timedOut() {
    final onset = _onset;
    if (!mounted || onset == null) return;
    _record(
      TrialRecord(
        index: _trial,
        phase: 'test',
        stimulus: {'wait_ms': calibrationWaitsMs[_trial]},
        onsetMs: onset,
        timedOut: true,
      ),
    );
  }

  Future<void> _record(TrialRecord t) async {
    _timeout?.cancel();
    setState(() {
      _circle = false;
      _onset = null;
    });
    await widget.store.addTrial(_runId!, t);
    if (!mounted) return;
    _trial++;
    if (_trial < calibrationWaitsMs.length) {
      _schedule();
      return;
    }
    await widget.store.endTaskRun(_runId!, endedAt: clock.now().toUtc());
    if (!mounted) return;
    setState(() => _stage = _Stage.done);
    widget.cues.play(Cue.calibDone);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Widget body = switch (_stage) {
      _Stage.measuring => const Center(child: CircularProgressIndicator()),
      _Stage.intro => Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: FilledButton(
            key: const Key('calib-start'),
            onPressed: _start,
            style: FilledButton.styleFrom(shape: const CircleBorder()),
            child: const Icon(
              Icons.play_arrow_rounded,
              size: 140,
              semanticLabel: 'Başla',
            ),
          ),
        ),
      ),
      _Stage.trials => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        child: SizedBox.expand(
          child: Center(
            child: _circle
                ? Container(
                    key: const Key('calib-circle'),
                    width: 220,
                    height: 220,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF1A1A1A),
                    ),
                  )
                : const SizedBox(width: 220, height: 220),
          ),
        ),
      ),
      _Stage.done => Center(
        child: Icon(Icons.check_circle, size: 160, color: scheme.primary),
      ),
    };
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: body),
    );
  }
}
