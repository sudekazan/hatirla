import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../data/models.dart';
import '../rt/rt_clock.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'hand_demo.dart';
import 'task_intro.dart';
import 'two_choice_task.dart' show StoreTrialSink, TrialSink;

const String spatialSpanTask = 'spatial_span';

/// Sunumda bir karenin yandığı süre (tasarım Bölüm 8.4).
const int spanLitMs = 1000;

/// Sunumda kareler arasındaki boşluk; dizinin başında da bu kadar beklenir.
const int spanGapMs = 500;

/// Dokunulan karenin yandığı süre. Bu sürede gelen dokunuşlar yok sayılır.
const int spanTapLitMs = 200;

/// Yanıt sırasında hiç dokunulmazsa dizinin yanlış sayıldığı süre.
const int spanIdleTimeoutMs = 15000;

/// Görevin toplam süresi; aşılırsa o anki dizi bitince görev durur.
const int spanTimeLimitMs = 120000;

/// Bir dizinin yanıtı bitince sıradaki dizinin sunumuna kadar bekleme.
const int spanBetweenMs = 1000;

/// Karenin kenarı (dp).
const double spanSquareSize = 72;

/// Karelerin bulunduğu alanın en/boy oranı (3a planı, karar 6).
const double spanAreaAspect = 3 / 4;

/// El gösteriminde kullanılan yerleşim (uyaran dosyalarındakiyle aynı).
const List<Offset> spanDemoLayout = [
  Offset(0.15, 0.10),
  Offset(0.55, 0.09),
  Offset(0.85, 0.22),
  Offset(0.35, 0.30),
  Offset(0.70, 0.45),
  Offset(0.12, 0.52),
  Offset(0.45, 0.62),
  Offset(0.85, 0.75),
  Offset(0.25, 0.88),
];

Alignment _alignOf(Offset p) => Alignment(p.dx * 2 - 1, p.dy * 2 - 1);

Widget _demoSquares(Set<int> lit) => Builder(
  builder: (context) => LayoutBuilder(
    builder: (context, c) {
      const size = 34.0;
      return Stack(
        children: [
          for (var i = 0; i < spanDemoLayout.length; i++)
            Positioned(
              left: spanDemoLayout[i].dx * c.maxWidth - size / 2,
              top: spanDemoLayout[i].dy * c.maxHeight - size / 2,
              child: _Square(size: size, lit: lit.contains(i)),
            ),
        ],
      );
    },
  ),
);

/// El gösterimi: iki kare sırayla yanar, el aynı sırayla dokunur.
List<DemoStep> spatialSpanDemo() => [
  DemoStep(
    scene: _demoSquares({}),
    duration: const Duration(milliseconds: 800),
  ),
  DemoStep(
    scene: _demoSquares({3}),
    duration: const Duration(milliseconds: 1000),
  ),
  DemoStep(
    scene: _demoSquares({6}),
    duration: const Duration(milliseconds: 1000),
  ),
  DemoStep(
    scene: _demoSquares({}),
    hand: const Alignment(0, 0.9),
    duration: const Duration(milliseconds: 800),
  ),
  DemoStep(
    scene: _demoSquares({3}),
    hand: _alignOf(spanDemoLayout[3]),
    press: true,
    duration: const Duration(milliseconds: 1200),
  ),
  DemoStep(
    scene: _demoSquares({6}),
    hand: _alignOf(spanDemoLayout[6]),
    press: true,
    duration: const Duration(milliseconds: 1200),
  ),
];

/// Uzamsal bellek dizisi görevi (tasarım Bölüm 8.4).
class SpatialSpanTask implements TaskStep {
  SpatialSpanTask(this.set, {this.sinkFor});

  final SpatialSpanSet set;

  /// Testler için; verilmezse denemeler oturum kaydına yazılır.
  final TrialSink Function(TaskStepContext ctx)? sinkFor;

  final _interruptions = ValueNotifier<int>(0);

  @override
  String get task => spatialSpanTask;

  @override
  Widget build(TaskStepContext ctx) {
    final long = usesLongIntro(ctx.sessionIndex);
    return SpatialSpanView(
      key: const ValueKey(spatialSpanTask),
      set: set,
      sink:
          sinkFor?.call(ctx) ??
          StoreTrialSink(ctx.store, ctx.sessionId, spatialSpanTask, set.setId),
      rt: ctx.rt,
      cues: ctx.cues,
      practice: isPracticeSession(ctx.sessionIndex),
      intro: long ? Cue.spanLong : Cue.spanIntro,
      demo: long ? spatialSpanDemo() : null,
      priorAttempts: ctx.priorAttempts,
      allowRestart: ctx.allowRestart,
      onDone: ctx.done,
      interruptions: _interruptions,
    );
  }

  @override
  void onInterrupted() => _interruptions.value++;
}

enum _Stage { intro, running, done }

class SpatialSpanView extends StatefulWidget {
  const SpatialSpanView({
    super.key,
    required this.set,
    required this.sink,
    required this.rt,
    required this.cues,
    required this.practice,
    required this.intro,
    required this.priorAttempts,
    required this.onDone,
    this.demo,
    this.allowRestart = true,
    this.interruptions,
  });

  final SpatialSpanSet set;
  final TrialSink sink;
  final RtClock rt;
  final CuePlayer cues;

  /// Oturum 0: bütün diziler çalışır, ilerleme kuralı ve süre sınırı yoktur,
  /// her dizinin sonunda ton çalar.
  final bool practice;
  final Cue intro;
  final List<DemoStep>? demo;
  final int priorAttempts;
  final bool allowRestart;
  final VoidCallback onDone;
  final ValueListenable<int>? interruptions;

  @override
  State<SpatialSpanView> createState() => _SpatialSpanViewState();
}

class _SpatialSpanViewState extends State<SpatialSpanView> {
  late final TrialSink _sink = widget.sink;
  late int _attempts = widget.priorAttempts;

  _Stage _stage = _Stage.intro;
  bool _starting = false;
  int _seq = 0;
  int? _lit;
  bool _responding = false;
  bool _tapLocked = false;
  double? _onset;
  double? _lastTap;
  double _startMs = 0;
  final List<int> _taps = [];
  final List<bool> _correct = [];
  Timer? _timer;
  Timer? _idle;
  Timer? _tapTimer;
  Future<void> _writes = Future.value();

  List<List<int>> get _sequences => widget.set.sequences;

  @override
  void initState() {
    super.initState();
    widget.interruptions?.addListener(_onInterrupted);
  }

  @override
  void dispose() {
    widget.interruptions?.removeListener(_onInterrupted);
    _cancelTimers();
    super.dispose();
  }

  void _cancelTimers() {
    _timer?.cancel();
    _idle?.cancel();
    _tapTimer?.cancel();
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
    _correct.clear();
    _startMs = widget.rt.nowMs();
    setState(() {
      _stage = _Stage.running;
      _seq = 0;
    });
    _present();
  }

  void _present() {
    setState(() {
      _lit = null;
      _responding = false;
      _tapLocked = false;
      _onset = null;
      _taps.clear();
    });
    _timer = Timer(const Duration(milliseconds: spanGapMs), () => _light(0));
  }

  void _light(int k) {
    if (!mounted || _stage != _Stage.running) return;
    final seq = _sequences[_seq];
    setState(() => _lit = seq[k]);
    _timer = Timer(const Duration(milliseconds: spanLitMs), () {
      if (!mounted || _stage != _Stage.running) return;
      if (k < seq.length - 1) {
        setState(() => _lit = null);
        _timer = Timer(
          const Duration(milliseconds: spanGapMs),
          () => _light(k + 1),
        );
      } else {
        _beginResponse();
      }
    });
  }

  void _beginResponse() {
    setState(() {
      _lit = null;
      _responding = true;
    });
    widget.cues.play(Cue.spanYourTurn);
    // Yanıt başlangıcı: karelerin söndüğü karenin hemen ardından.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_responding || _onset != null) return;
      _onset = widget.rt.nowMs();
    });
    _armIdle();
  }

  void _armIdle() {
    _idle?.cancel();
    _idle = Timer(
      const Duration(milliseconds: spanIdleTimeoutMs),
      () => _endSequence(timedOut: true),
    );
  }

  void _onDown(int square) {
    if (_stage != _Stage.running || !_responding || _tapLocked) return;
    final at = widget.rt.nowMs();
    _onset ??= at;
    _taps.add(square);
    _lastTap = at;
    _tapTimer?.cancel();
    setState(() {
      _lit = square;
      _tapLocked = true;
    });
    final done = _taps.length >= _sequences[_seq].length;
    if (done) {
      _idle?.cancel();
    } else {
      _armIdle();
    }
    _tapTimer = Timer(const Duration(milliseconds: spanTapLitMs), () {
      if (!mounted) return;
      setState(() {
        _lit = null;
        _tapLocked = false;
      });
    });
    if (done) _endSequence(timedOut: false);
  }

  void _endSequence({required bool timedOut}) {
    if (!mounted || _stage != _Stage.running || !_responding) return;
    _idle?.cancel();
    final seq = _sequences[_seq];
    final correct = !timedOut && listEquals(_taps, seq);
    final onset = _onset;
    final last = timedOut ? null : _lastTap;
    _record(
      TrialRecord(
        index: _seq,
        phase: widget.practice ? 'practice' : 'test',
        stimulus: {
          'sequence': [...seq],
          'length': seq.length,
        },
        response: {
          'taps': [..._taps],
        },
        correct: correct,
        onsetMs: onset,
        responseMs: last,
        rtMs: last == null || onset == null ? null : last - onset,
        timedOut: timedOut,
      ),
    );
    if (widget.practice) {
      unawaited(widget.cues.playTone(correct ? Tone.correct : Tone.wrong));
    }
    _correct.add(correct);
    setState(() => _responding = false);
    if (_shouldStop()) {
      _finish();
      return;
    }
    _seq++;
    _timer = Timer(const Duration(milliseconds: spanBetweenMs), () {
      if (mounted && _stage == _Stage.running) _present();
    });
  }

  bool _shouldStop() {
    if (_seq >= _sequences.length - 1) return true;
    if (widget.practice) return false;
    if (widget.rt.nowMs() - _startMs > spanTimeLimitMs) return true;
    // Her uzunlukta iki dizi: ikisi de yanlışsa görev biter.
    return _seq.isOdd && !_correct[_seq] && !_correct[_seq - 1];
  }

  void _record(TrialRecord t) {
    _writes = _writes.then((_) => _sink.addTrial(t));
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _stage = _Stage.done);
    await _writes;
    await _sink.endRun(interrupted: false);
    if (mounted) widget.onDone();
  }

  Future<void> _onInterrupted() async {
    if (_stage != _Stage.running) return;
    _cancelTimers();
    setState(() {
      _stage = _Stage.done;
      _lit = null;
      _responding = false;
      _tapLocked = false;
    });
    await _writes;
    await _sink.endRun(interrupted: true);
    if (!mounted) return;
    if (_attempts >= maxTaskAttempts || !widget.allowRestart) {
      widget.onDone();
      return;
    }
    setState(() => _stage = _Stage.intro);
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.intro => TaskIntro(
      icon: Icons.apps,
      cue: widget.intro,
      cues: widget.cues,
      onStart: _start,
      demo: widget.demo,
    ),
    _Stage.running || _Stage.done => Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: AspectRatio(
          aspectRatio: spanAreaAspect,
          child: LayoutBuilder(
            builder: (context, c) => Stack(
              children: [
                for (var i = 0; i < widget.set.layout.length; i++)
                  Positioned(
                    left:
                        widget.set.layout[i].dx * c.maxWidth -
                        spanSquareSize / 2,
                    top:
                        widget.set.layout[i].dy * c.maxHeight -
                        spanSquareSize / 2,
                    child: Listener(
                      key: Key('span-square-$i'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (_) => _onDown(i),
                      child: _Square(
                        size: spanSquareSize,
                        lit: _lit == i,
                        litKey: Key('span-lit-$i'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  };
}

/// Kare: yanınca koyu dolgu ve kalın kenarlık (renk tek başına anlam taşımaz).
class _Square extends StatelessWidget {
  const _Square({required this.size, required this.lit, this.litKey});

  final double size;
  final bool lit;
  final Key? litKey;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: lit ? litKey : null,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: lit ? c.onSurface : c.surfaceContainerHighest,
        border: Border.all(color: c.onSurface, width: lit ? 6 : 2),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
