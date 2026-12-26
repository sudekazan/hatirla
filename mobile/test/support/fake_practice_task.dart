import 'package:clock/clock.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:material_ui/material_ui.dart';

/// Kayıt açıp kapatan sahte görev; kesinti kuralı gerçek görevlerdeki gibidir.
class FakePracticeTask implements TaskStep {
  FakePracticeTask(this.task);

  @override
  final String task;
  final contexts = <TaskStepContext>[];
  final _interrupts = ValueNotifier<int>(0);

  @override
  Widget build(TaskStepContext ctx) {
    contexts.add(ctx);
    return _FakeView(key: ValueKey(task), task: this, ctx: ctx);
  }

  @override
  void onInterrupted() => _interrupts.value++;
}

class _FakeView extends StatefulWidget {
  const _FakeView({super.key, required this.task, required this.ctx});
  final FakePracticeTask task;
  final TaskStepContext ctx;

  @override
  State<_FakeView> createState() => _FakeViewState();
}

class _FakeViewState extends State<_FakeView> {
  late int attempts = widget.ctx.priorAttempts;
  int? run;

  @override
  void initState() {
    super.initState();
    widget.task._interrupts.addListener(_cut);
  }

  @override
  void dispose() {
    widget.task._interrupts.removeListener(_cut);
    super.dispose();
  }

  Future<void> _start() async {
    final id = await widget.ctx.store.startTaskRun(
      widget.ctx.sessionId,
      task: widget.task.task,
      setId: 'v1-s00-${widget.task.task}',
      startedAt: clock.now().toUtc(),
      restarted: attempts > 0,
    );
    attempts++;
    setState(() => run = id);
  }

  Future<void> _finish() async {
    await widget.ctx.store.endTaskRun(run!, endedAt: clock.now().toUtc());
    widget.ctx.done();
  }

  Future<void> _cut() async {
    final r = run;
    if (r == null) return;
    run = null;
    await widget.ctx.store.endTaskRun(
      r,
      endedAt: clock.now().toUtc(),
      interrupted: true,
    );
    if (attempts >= maxTaskAttempts || !widget.ctx.allowRestart) {
      widget.ctx.done();
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: run == null
        ? FilledButton(
            key: Key('fake-start-${widget.task.task}'),
            onPressed: _start,
            child: const Text('başla'),
          )
        : FilledButton(
            key: Key('fake-finish-${widget.task.task}'),
            onPressed: _finish,
            child: const Text('bitir'),
          ),
  );
}

const names = ['object_location', 'flanker', 'choice_rt', 'spatial_span'];

List<FakePracticeTask> fakeTasks() => [
  for (final n in names) FakePracticeTask(n),
];
