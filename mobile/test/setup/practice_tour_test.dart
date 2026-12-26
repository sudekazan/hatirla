import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/setup/practice_tour.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_practice_task.dart';
import '../support/fake_rt.dart';
import '../support/test_db.dart';

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

Future<(SessionStore, String)> session0(WidgetTester t) => real(t, () async {
  final s = SessionStore(await openTestDb());
  final id = await s.startSession(
    index: 0,
    localDate: LocalDate(2027, 1, 5),
    startedAt: DateTime.utc(2027, 1, 5, 7),
    tzOffsetMinutes: 180,
    gapDays: null,
    appVersion: '0.1.0+1',
  );
  final c = await s.startTaskRun(
    id,
    task: 'calibration',
    setId: 'calibration-v1',
    startedAt: DateTime.utc(2027, 1, 5, 7),
  );
  await s.endTaskRun(c, endedAt: DateTime.utc(2027, 1, 5, 7, 1));
  return (s, id);
});

Future<int> runCount(WidgetTester t, SessionStore s, String id) async =>
    (await real(
      t,
      () => s.taskAttempts(id),
    )).values.fold<int>(0, (a, b) => a + b);

Future<void> openTour(
  WidgetTester t,
  SessionStore s,
  String id,
  List<FakePracticeTask> tasks,
  VoidCallback onDone,
) async {
  await t.pumpWidget(
    HatirlaApp(
      home: Scaffold(
        body: PracticeTour(
          store: s,
          sessionId: id,
          tasks: tasks,
          cues: RecordingCuePlayer(),
          rt: ManualRtClock(),
          onDone: onDone,
        ),
      ),
    ),
  );
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
}

Future<void> tapReal(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
}

Future<void> interrupt(WidgetTester t) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
}

void main() {
  test('budget rules', () {
    expect(canStartPracticeTour(8), isTrue);
    expect(canStartPracticeTour(9), isFalse);
    expect(practiceAllowsRestart(usedRuns: 7, remainingTasks: 4), isTrue);
    expect(practiceAllowsRestart(usedRuns: 8, remainingTasks: 4), isFalse);
  });

  testWidgets('runs four practice tasks in order then calls onDone', (t) async {
    final (s, id) = await session0(t);
    final tasks = fakeTasks();
    var done = 0;
    await openTour(t, s, id, tasks, () => done++);
    for (final n in names) {
      await tapReal(t, 'fake-start-$n');
      await tapReal(t, 'fake-finish-$n');
    }
    expect(done, 1);
    for (final task in tasks) {
      final ctx = task.contexts.last;
      expect(ctx.sessionIndex, 0);
      expect(ctx.sessionId, id);
      expect(ctx.priorAttempts, 0);
      expect(ctx.allowRestart, isTrue);
    }
    final attempts = await real(t, () => s.taskAttempts(id));
    expect(attempts.keys.toList(), ['calibration', ...names]);
  });

  testWidgets('practice tour keeps session 0 within 12 runs', (t) async {
    final (s, id) = await session0(t);
    var done = 0;
    // Birinci tur kesintisiz: 1 + 4 = 5 kayıt.
    await openTour(t, s, id, fakeTasks(), () => done++);
    for (final n in names) {
      await tapReal(t, 'fake-start-$n');
      await tapReal(t, 'fake-finish-$n');
    }
    expect(done, 1);
    expect(await runCount(t, s, id), 5);
    expect(canStartPracticeTour(5), isTrue);

    // İkinci tur: her görev bir kez kesilir.
    await t.pumpWidget(const SizedBox());
    final second = fakeTasks();
    await openTour(t, s, id, second, () => done++);
    for (final n in names.take(3)) {
      await tapReal(t, 'fake-start-$n');
      await interrupt(t);
      expect(find.byKey(Key('fake-start-$n')), findsOneWidget);
      await tapReal(t, 'fake-start-$n');
      await tapReal(t, 'fake-finish-$n');
      expect(await runCount(t, s, id), lessThanOrEqualTo(12));
    }
    expect(await runCount(t, s, id), 11);
    expect(second[3].contexts.last.allowRestart, isFalse);
    await tapReal(t, 'fake-start-spatial_span');
    await interrupt(t);
    expect(done, 2);
    expect(await runCount(t, s, id), 12);
    expect(canStartPracticeTour(12), isFalse);
  });
}
