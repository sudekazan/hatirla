import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../data/models.dart';
import '../data/session_store.dart';
import '../rt/rt_clock.dart';
import '../session/session_flow.dart';

/// Bir deneme turundaki görev sayısı.
const int practiceTourTasks = 4;

/// Tur yalnızca dört görevin kaydına yer varsa başlatılabilir (sunucu bir
/// oturumda en fazla [maxTaskRunsPerSession] görev kaydı kabul eder).
bool canStartPracticeTour(int usedRuns) =>
    usedRuns + practiceTourTasks <= maxTaskRunsPerSession;

/// Kesilen görev ancak baştan başlatılması kalan görevlerin yerini almıyorsa
/// yeniden başlatılır.
bool practiceAllowsRestart({
  required int usedRuns,
  required int remainingTasks,
}) => usedRuns + remainingTasks + 1 <= maxTaskRunsPerSession;

/// Oturum 0'daki deneme turu: dört alıştırmayı sırayla çalıştırır.
class PracticeTour extends StatefulWidget {
  const PracticeTour({
    super.key,
    required this.store,
    required this.sessionId,
    required this.tasks,
    required this.cues,
    required this.rt,
    required this.onDone,
  });

  final SessionStore store;
  final String sessionId;
  final List<TaskStep> tasks;
  final CuePlayer cues;
  final RtClock rt;
  final VoidCallback onDone;

  @override
  State<PracticeTour> createState() => _PracticeTourState();
}

class _PracticeTourState extends State<PracticeTour>
    with WidgetsBindingObserver {
  int _i = -1;
  bool _allowRestart = true;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _advance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_i >= 0 && _i < widget.tasks.length) {
        widget.tasks[_i].onInterrupted();
      }
    }
  }

  /// [from] verilirse yalnızca hâlâ o görevdeysek ilerler.
  Future<void> _advance([int? from]) async {
    if (from != null && from != _i) return;
    final next = _i + 1;
    if (next >= widget.tasks.length) {
      if (_finished) return;
      _finished = true;
      setState(() => _i = next);
      widget.onDone();
      return;
    }
    final attempts = await widget.store.taskAttempts(widget.sessionId);
    final used = attempts.values.fold<int>(0, (a, b) => a + b);
    if (!mounted) return;
    setState(() {
      _i = next;
      _allowRestart = practiceAllowsRestart(
        usedRuns: used,
        remainingTasks: widget.tasks.length - next,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_i < 0 || _i >= widget.tasks.length) {
      return const Center(child: CircularProgressIndicator());
    }
    final at = _i;
    return widget.tasks[at].build(
      TaskStepContext(
        store: widget.store,
        sessionId: widget.sessionId,
        sessionIndex: practiceSession,
        cues: widget.cues,
        rt: widget.rt,
        // Her tur yeni kayıtlarla başlar; baştan başlama yalnızca kesintide.
        priorAttempts: 0,
        allowRestart: _allowRestart,
        done: () => _advance(at),
      ),
    );
  }
}
