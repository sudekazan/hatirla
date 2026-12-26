import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../data/models.dart';
import '../protocol/protocol.dart' show closingSession;
import '../rt/rt_clock.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'hand_demo.dart';
import 'object_images.dart';
import 'task_intro.dart';
import 'two_choice_task.dart' show StoreTrialSink, TrialSink;

const String objectLocationTask = 'object_location';

/// Çalışmada bir nesnenin hücresinde göründüğü süre (tasarım Bölüm 8.1).
const int objectStudyMs = 3000;

/// Çalışmada nesneler arasındaki boşluk.
const int objectStudyGapMs = 500;

/// Hatırlamada nesne başına en uzun süre.
const int objectRecallTimeoutMs = 20000;

/// Dokunulan hücrenin vurgulandığı süre; bu sürede gelen dokunuşlar yok sayılır.
const int objectCellLitMs = 200;

/// Hatırlamada yanıttan (ya da zaman aşımından) sonra sıradaki nesneye kadar boşluk.
const int objectRecallGapMs = 300;

/// Her bölümden önce sesle birlikte gösterilen boş ızgaranın süresi.
const Duration objectPartLeadIn = Duration(milliseconds: 2000);

/// Hücrenin en küçük kenarı (dp).
const double objectCellMinSize = 72;

/// Hatırlamada ızgaranın üstündeki sorulan nesnenin alanı (dp).
const double objectPromptSize = 96;

enum _PartKind { delayed, study, immediate }

class _Part {
  const _Part(this.kind, this.order);
  final _PartKind kind;
  final List<String> order;

  String get phase => switch (kind) {
    _PartKind.delayed => 'delayed_recall',
    _PartKind.study => 'study',
    _PartKind.immediate => 'immediate_recall',
  };
}

/// Sırası olan bölümler: gecikmeli hatırlama → çalışma → anlık hatırlama.
List<_Part> _partsOf(ObjectLocationSet s) => [
  if (s.delayedOrder case final o?) _Part(_PartKind.delayed, o),
  if (s.studyOrder case final o?) _Part(_PartKind.study, o),
  if (s.immediateOrder case final o?) _Part(_PartKind.immediate, o),
];

Widget _demoGrid({String? inCell, String? prompt, int? lit}) => Builder(
  builder: (context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: prompt == null
              ? null
              : Image.asset(objectImage(prompt), width: 44, height: 44),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    for (var r = 0; r < 4; r++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var k = 0; k < 4; k++)
                              Expanded(
                                child: Container(
                                  margin: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: lit == r * 4 + k
                                        ? c.onSurface
                                        : c.surfaceContainerHighest,
                                    border: Border.all(color: c.outline),
                                  ),
                                  child: inCell != null && r * 4 + k == 6
                                      ? Image.asset(objectImage(inCell))
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  },
);

/// El gösterimi: bir nesne kendi hücresinde görünür ve kaybolur; sonra üstte
/// sorulur, el o hücreye dokunur.
List<DemoStep> objectLocationDemo() => [
  DemoStep(scene: _demoGrid(), duration: const Duration(milliseconds: 800)),
  DemoStep(
    scene: _demoGrid(inCell: 'apple'),
    duration: const Duration(milliseconds: 1800),
  ),
  DemoStep(scene: _demoGrid(), duration: const Duration(milliseconds: 800)),
  DemoStep(
    scene: _demoGrid(prompt: 'apple'),
    hand: const Alignment(0, 0.95),
    duration: const Duration(milliseconds: 1200),
  ),
  DemoStep(
    scene: _demoGrid(prompt: 'apple', lit: 6),
    hand: const Alignment(0.05, 0.05),
    press: true,
    duration: const Duration(milliseconds: 1500),
  ),
];

/// Nesne–konum eşleştirme görevi (tasarım Bölüm 8.1).
class ObjectLocationTask implements TaskStep {
  ObjectLocationTask(this.set, {this.sinkFor});

  final ObjectLocationSet set;

  /// Testler için; verilmezse denemeler oturum kaydına yazılır.
  final TrialSink Function(TaskStepContext ctx)? sinkFor;

  final _interruptions = ValueNotifier<int>(0);

  @override
  String get task => objectLocationTask;

  @override
  Widget build(TaskStepContext ctx) {
    final long = usesLongIntro(ctx.sessionIndex);
    return ObjectLocationView(
      key: const ValueKey(objectLocationTask),
      set: set,
      sink:
          sinkFor?.call(ctx) ??
          StoreTrialSink(
            ctx.store,
            ctx.sessionId,
            objectLocationTask,
            set.setId,
          ),
      rt: ctx.rt,
      cues: ctx.cues,
      practice: isPracticeSession(ctx.sessionIndex),
      intro: ctx.sessionIndex == closingSession
          ? Cue.objectFinal
          : (long ? Cue.objectLong : Cue.objectIntro),
      demo: long ? objectLocationDemo() : null,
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

class ObjectLocationView extends StatefulWidget {
  const ObjectLocationView({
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

  final ObjectLocationSet set;
  final TrialSink sink;
  final RtClock rt;
  final CuePlayer cues;

  /// Oturum 0: denemeler `practice`, hatırlamada her yanıtta ton.
  final bool practice;
  final Cue intro;
  final List<DemoStep>? demo;
  final int priorAttempts;
  final bool allowRestart;
  final VoidCallback onDone;
  final ValueListenable<int>? interruptions;

  @override
  State<ObjectLocationView> createState() => _ObjectLocationViewState();
}

class _ObjectLocationViewState extends State<ObjectLocationView> {
  late final TrialSink _sink = widget.sink;
  late final List<_Part> _parts = _partsOf(widget.set);
  late int _attempts = widget.priorAttempts;

  _Stage _stage = _Stage.intro;
  bool _starting = false;
  int _part = 0;
  int _item = 0;
  int _index = 0;

  /// Çalışmada hücresinde gösterilen nesne.
  String? _studied;

  /// Hatırlamada sorulan nesne.
  String? _asked;
  bool _accepting = false;
  int? _lit;
  double? _onset;
  Timer? _timer;
  Timer? _timeout;
  Future<void> _writes = Future.value();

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
    _timeout?.cancel();
  }

  bool get _live => mounted && _stage == _Stage.running;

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
    setState(() {
      _stage = _Stage.running;
      _part = 0;
      _index = 0;
    });
    _beginPart();
  }

  void _beginPart() {
    if (_part >= _parts.length) {
      _finish();
      return;
    }
    final kind = _parts[_part].kind;
    widget.cues.play(
      kind == _PartKind.study ? Cue.objectStudy : Cue.objectRecall,
    );
    setState(() {
      _item = 0;
      _studied = null;
      _asked = null;
      _lit = null;
    });
    _timer = Timer(objectPartLeadIn, _showItem);
  }

  void _nextItem() {
    if (!_live) return;
    _item++;
    if (_item >= _parts[_part].order.length) {
      _part++;
      _beginPart();
    } else {
      _showItem();
    }
  }

  void _showItem() {
    if (!_live) return;
    final part = _parts[_part];
    final object = part.order[_item];
    final study = part.kind == _PartKind.study;
    setState(() {
      _studied = study ? object : null;
      _asked = study ? null : object;
      _accepting = !study;
      _onset = null;
      _lit = null;
    });
    // Başlangıç zamanı: nesnenin çizildiği karenin hemen ardından.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_live) return;
      _onset = widget.rt.nowMs();
      if (study) _recordStudy(object);
    });
    if (study) {
      _timer = Timer(const Duration(milliseconds: objectStudyMs), () {
        if (!_live) return;
        setState(() => _studied = null);
        _timer = Timer(
          const Duration(milliseconds: objectStudyGapMs),
          _nextItem,
        );
      });
    } else {
      _timeout = Timer(
        const Duration(milliseconds: objectRecallTimeoutMs),
        _timedOut,
      );
    }
  }

  Map<String, Object?> _stimulus(String object, String phase) => {
    'object': object,
    'cell': widget.set.cellOf(object),
    if (widget.practice) 'part': phase,
  };

  String _phase(String real) => widget.practice ? 'practice' : real;

  void _recordStudy(String object) {
    final phase = _parts[_part].phase;
    _record(
      TrialRecord(
        index: _index++,
        phase: _phase(phase),
        stimulus: _stimulus(object, phase),
        onsetMs: _onset,
      ),
    );
  }

  void _onDown(int cell, PointerDownEvent e) {
    final object = _asked;
    final onset = _onset;
    if (!_live || !_accepting || object == null || onset == null) return;
    final at = widget.rt.nowMs();
    _accepting = false;
    _timeout?.cancel();
    final phase = _parts[_part].phase;
    final correct = cell == widget.set.cellOf(object);
    _record(
      TrialRecord(
        index: _index++,
        phase: _phase(phase),
        stimulus: _stimulus(object, phase),
        response: {'cell': cell},
        correct: correct,
        onsetMs: onset,
        responseMs: at,
        rtMs: at - onset,
        rawEventMs: e.timeStamp.inMicroseconds / 1000,
      ),
    );
    _tone(correct);
    setState(() {
      _asked = null;
      _lit = cell;
    });
    _timer = Timer(const Duration(milliseconds: objectCellLitMs), () {
      if (!_live) return;
      setState(() => _lit = null);
      _timer = Timer(
        const Duration(milliseconds: objectRecallGapMs),
        _nextItem,
      );
    });
  }

  void _timedOut() {
    final object = _asked;
    if (!_live || !_accepting || object == null) return;
    _accepting = false;
    final phase = _parts[_part].phase;
    _record(
      TrialRecord(
        index: _index++,
        phase: _phase(phase),
        stimulus: _stimulus(object, phase),
        correct: false,
        onsetMs: _onset,
        timedOut: true,
      ),
    );
    _tone(false);
    setState(() => _asked = null);
    _timer = Timer(const Duration(milliseconds: objectRecallGapMs), _nextItem);
  }

  void _tone(bool correct) {
    if (widget.practice) {
      unawaited(widget.cues.playTone(correct ? Tone.correct : Tone.wrong));
    }
  }

  void _record(TrialRecord t) {
    _writes = _writes.then((_) => _sink.addTrial(t));
  }

  Future<void> _finish() async {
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
      _studied = null;
      _asked = null;
      _accepting = false;
      _lit = null;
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
      icon: Icons.grid_view,
      cue: widget.intro,
      cues: widget.cues,
      onStart: _start,
      demo: widget.demo,
    ),
    _Stage.running || _Stage.done => _grid(context),
  };

  Widget _grid(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final asked = _asked;
    final rows = widget.set.rows;
    final cols = widget.set.cols;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          SizedBox(
            height: objectPromptSize,
            child: asked == null
                ? null
                : Center(
                    child: KeyedSubtree(
                      key: const Key('object-prompt'),
                      child: Image.asset(
                        objectImage(asked),
                        key: ValueKey(asked),
                        width: objectPromptSize - 8,
                        height: objectPromptSize - 8,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: cols / rows,
                child: Column(
                  children: [
                    for (var r = 0; r < rows; r++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var k = 0; k < cols; k++)
                              Expanded(child: _cell(c, r * cols + k)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(ColorScheme c, int i) {
    final lit = _lit == i;
    final studied = _studied;
    final showHere = studied != null && widget.set.cellOf(studied) == i;
    return Listener(
      key: Key('object-cell-$i'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _onDown(i, e),
      child: Container(
        key: lit ? Key('object-lit-$i') : null,
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: lit ? c.onSurface : c.surfaceContainerHighest,
          border: Border.all(color: c.onSurface, width: lit ? 6 : 1.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: showHere
            ? Image.asset(
                objectImage(studied),
                key: Key('object-study-$studied'),
                excludeFromSemantics: true,
              )
            : null,
      ),
    );
  }
}
