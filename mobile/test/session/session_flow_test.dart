import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

class FakeTask extends TaskStep {
  FakeTask(this.task);
  @override
  final String task;
  @override
  Widget build(TaskStepContext ctx) => const SizedBox();
  @override
  void onInterrupted() {}
}

List<Type> types(List<SessionStep> s) => s.map((x) => x.runtimeType).toList();

void main() {
  test('daily session steps without tasks', () {
    expect(
      types(
        stepsFor(
          3,
          answered: false,
          finishedTasks: {},
          dailyTasks: [],
          closingTasks: [],
        ),
      ),
      [PreQuestions, EndQuestion, Thanks],
    );
  });

  test('resume skips answered questions', () {
    expect(
      types(
        stepsFor(
          3,
          answered: true,
          finishedTasks: {},
          dailyTasks: [],
          closingTasks: [],
        ),
      ),
      [EndQuestion, Thanks],
    );
  });

  test('closing session thanks with allDone', () {
    final s = stepsFor(
      15,
      answered: false,
      finishedTasks: {},
      dailyTasks: [],
      closingTasks: [],
    );
    expect(types(s), [Thanks]);
    expect((s.single as Thanks).cue, Cue.allDone);
  });

  test('daily thanks uses sessionThanks', () {
    final s = stepsFor(
      1,
      answered: true,
      finishedTasks: {},
      dailyTasks: [],
      closingTasks: [],
    );
    expect((s.last as Thanks).cue, Cue.sessionThanks);
  });

  test('finished tasks are skipped in order', () {
    final tasks = [
      FakeTask('flanker'),
      FakeTask('choice_rt'),
      FakeTask('spatial_span'),
    ];
    final s = stepsFor(
      4,
      answered: true,
      finishedTasks: {'choice_rt'},
      dailyTasks: tasks,
      closingTasks: [],
    );
    expect(s.whereType<RunTask>().map((r) => r.step.task), [
      'flanker',
      'spatial_span',
    ]);
    final closing = stepsFor(
      15,
      answered: false,
      finishedTasks: {},
      dailyTasks: tasks,
      closingTasks: [FakeTask('shape_copy')],
    );
    expect(closing.whereType<RunTask>().map((r) => r.step.task), [
      'shape_copy',
    ]);
  });

  test('task context carries session and cues', () async {
    var done = 0;
    final ctx = TaskStepContext(
      store: SessionStore(await openTestDb()),
      sessionId: 'x',
      sessionIndex: 3,
      cues: RecordingCuePlayer(),
      rt: ManualRtClock(),
      priorAttempts: 0,
      done: () => done++,
    );
    ctx.done();
    expect(done, 1);
  });
}
