import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/choice_rt_task.dart';
import 'package:hatirla/tasks/response_pad.dart';
import 'package:hatirla/tasks/two_choice_task.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

const smallSet = ChoiceRtSet(
  setId: 'v1-s03-choice_rt',
  warmup: [
    ChoiceRtTrial(side: Side.left, waitMs: 1000),
    ChoiceRtTrial(side: Side.right, waitMs: 1200),
  ],
  trials: [
    ChoiceRtTrial(side: Side.right, waitMs: 800),
    ChoiceRtTrial(side: Side.left, waitMs: 900),
    ChoiceRtTrial(side: Side.right, waitMs: 1000),
  ],
);

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

class Harness {
  Harness(this.task, this.sink, this.rt, this.cues);

  final ChoiceRtTask task;
  final MemoryTrialSink sink;
  final ManualRtClock rt;
  final RecordingCuePlayer cues;
  int done = 0;
}

Future<Harness> open(
  WidgetTester t, {
  int priorAttempts = 0,
  SessionStore? store,
  String sessionId = 'x',
  bool memory = true,
  int session = 3,
  bool allowRestart = true,
  ChoiceRtSet set = smallSet,
}) async {
  final sink = MemoryTrialSink();
  final task = ChoiceRtTask(set, sinkFor: memory ? (_) => sink : null);
  final h = Harness(task, sink, ManualRtClock(), RecordingCuePlayer());
  final s = store ?? SessionStore(await real(t, openTestDb));
  await t.pumpWidget(
    HatirlaApp(
      home: Scaffold(
        body: SafeArea(
          child: task.build(
            TaskStepContext(
              store: s,
              sessionId: sessionId,
              sessionIndex: session,
              allowRestart: allowRestart,
              cues: h.cues,
              rt: h.rt,
              priorAttempts: priorAttempts,
              done: () => h.done++,
            ),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return h;
}

Future<void> start(WidgetTester t) async {
  await t.tap(find.byKey(const Key('task-start')));
  await t.pump();
}

/// Bekleme süresi kadar ilerler; daire [at] anında çizilir.
Future<void> show(WidgetTester t, Harness h, int waitMs, double at) async {
  h.rt.t = at;
  await t.pump(Duration(milliseconds: waitMs));
  expect(find.byKey(const Key('choice-circle')), findsOneWidget);
}

Future<void> press(WidgetTester t, Harness h, Side side, double at) async {
  h.rt.t = at;
  await t.tapAt(t.getCenter(find.byKey(Key('pad-${side.name}'))));
  await t.pump();
}

/// Bütün denemeleri doğru (ya da [wrongAt] numaralı denemede yanlış) yanıtlar.
Future<void> runAll(WidgetTester t, Harness h, {int? wrongAt}) async {
  final all = [...smallSet.warmup, ...smallSet.trials];
  for (var i = 0; i < all.length; i++) {
    final base = 10000.0 * (i + 1);
    await show(t, h, all[i].waitMs, base);
    final side = i == wrongAt
        ? (all[i].side == Side.left ? Side.right : Side.left)
        : all[i].side;
    await press(t, h, side, base + 412);
  }
}

void main() {
  testWidgets('intro plays the cue and waits for start', (t) async {
    phone(t);
    final h = await open(t);
    expect(h.cues.played, [Cue.choiceIntro]);
    await t.tap(find.byKey(const Key('task-replay')));
    expect(h.cues.played, [Cue.choiceIntro, Cue.choiceIntro]);
    expect(h.sink.runs, isEmpty);
    await start(t);
    expect(h.sink.runs.single.restarted, isFalse);
    expect(h.cues.stops, greaterThan(0));
  });

  testWidgets('records warmup then test trials', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await runAll(t, h, wrongAt: 3);
    await t.pump();
    final run = h.sink.runs.single;
    expect(run.interrupted, isFalse);
    expect(h.done, 1);
    final tr = run.trials;
    expect(tr.map((x) => x.index), [0, 1, 2, 3, 4]);
    expect(tr.map((x) => x.phase), [
      'warmup',
      'warmup',
      'test',
      'test',
      'test',
    ]);
    expect(tr[0].stimulus, {'side': 'left', 'wait_ms': 1000});
    expect(tr[0].response, {'side': 'left'});
    expect(tr[0].onsetMs, 10000.0);
    expect(tr[0].responseMs, 10412.0);
    expect(tr[0].rtMs, 412.0);
    expect(tr[0].rawEventMs, isNotNull);
    expect(tr[0].timedOut, isFalse);
    expect(tr.map((x) => x.correct), [true, true, true, false, true]);
    expect(tr[3].response, {'side': 'right'});
    for (final x in tr) {
      expect(x.rtMs, x.responseMs! - x.onsetMs!);
    }
  });

  testWidgets('early tap is ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('choice-circle')), findsNothing);
    await press(t, h, Side.left, 500);
    expect(h.sink.runs.single.trials, isEmpty);
    await show(t, h, 500, 1000);
    await press(t, h, Side.left, 1300);
    expect(h.sink.runs.single.trials.single.rtMs, 300);
  });

  testWidgets('second tap in a trial is ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 1000, 1000);
    final c = t.getCenter(find.byKey(const Key('pad-left')));
    h.rt.t = 1300;
    await t.tapAt(c);
    await t.pump(const Duration(milliseconds: 50));
    h.rt.t = 1350;
    await t.tapAt(c);
    await t.pump();
    expect(h.sink.runs.single.trials, hasLength(1));
    expect(h.sink.runs.single.trials.single.rtMs, 300);
  });

  testWidgets('no tap times out after 3000 ms', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 1000, 1000);
    await t.pump(const Duration(milliseconds: 2999));
    expect(h.sink.runs.single.trials, isEmpty);
    await t.pump(const Duration(milliseconds: 1));
    final x = h.sink.runs.single.trials.single;
    expect(x.timedOut, isTrue);
    expect(x.correct, isFalse);
    expect(x.response, isNull);
    expect(x.rtMs, isNull);
    expect(x.responseMs, isNull);
    expect(x.onsetMs, 1000);
    expect(find.byKey(const Key('choice-circle')), findsNothing);
    await show(t, h, 1200, 5000);
  });

  testWidgets('pressed button is highlighted for 150 ms', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 1000, 1000);
    await press(t, h, Side.left, 1300);
    expect(find.byKey(const Key('pad-left-pressed')), findsOneWidget);
    expect(find.byKey(const Key('pad-right-pressed')), findsNothing);
    await t.pump(const Duration(milliseconds: 149));
    expect(find.byKey(const Key('pad-left-pressed')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2));
    expect(find.byKey(const Key('pad-left-pressed')), findsNothing);
    expect(find.byKey(const Key('pad-left')), findsOneWidget);
  });

  testWidgets('interruption restarts once then gives up', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 1000, 1000);
    await press(t, h, Side.left, 1300);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs.single.interrupted, isTrue);
    expect(h.sink.runs.single.trials, hasLength(1));
    expect(find.byKey(const Key('task-start')), findsOneWidget);
    expect(h.done, 0);
    // Uyaran zamanlayıcıları durmuş olmalı.
    await t.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('choice-circle')), findsNothing);

    await start(t);
    expect(h.sink.runs, hasLength(2));
    expect(h.sink.runs[1].restarted, isTrue);
    await show(t, h, 1000, 9000);
    await press(t, h, Side.left, 9250);
    expect(h.sink.runs[1].trials.single.index, 0);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs[1].interrupted, isTrue);
    expect(h.done, 1);
  });

  testWidgets('interruption before start does nothing', (t) async {
    phone(t);
    final h = await open(t);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs, isEmpty);
    expect(h.done, 0);
    expect(find.byKey(const Key('task-start')), findsOneWidget);
  });

  testWidgets('starts as restart when a prior attempt exists', (t) async {
    phone(t);
    final h = await open(t, priorAttempts: 1);
    await start(t);
    expect(h.sink.runs.single.restarted, isTrue);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs.single.interrupted, isTrue);
    expect(h.done, 1);
  });

  testWidgets('fits 360x640 at text scale 1.3', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final h = await open(t);
    expect(t.takeException(), isNull);
    await start(t);
    await show(t, h, 1000, 1000);
    expect(t.takeException(), isNull);
    for (final side in ['left', 'right']) {
      expect(
        t.getSize(find.byKey(Key('pad-$side'))).height,
        greaterThanOrEqualTo(minResponseButtonHeight),
      );
    }
    expect(minResponseButtonHeight, greaterThanOrEqualTo(96));
    final circle = t.getRect(find.byKey(const Key('choice-circle')));
    expect(
      const Rect.fromLTWH(0, 0, 360, 640).contains(circle.topLeft),
      isTrue,
    );
    expect(
      const Rect.fromLTWH(0, 0, 360, 640).contains(circle.bottomRight),
      isTrue,
    );
    // Daire, dokunulacak düğmenin üstünde.
    final pad = t.getRect(find.byKey(const Key('pad-left')));
    expect(circle.center.dx, closeTo(pad.center.dx, 1));
    expect(circle.bottom, lessThan(pad.top));
  });

  testWidgets('buttons keep a gap above the bottom edge', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 1000, 1000);
    final screenBottom = t.view.physicalSize.height / t.view.devicePixelRatio;
    final pad = t.getRect(find.byKey(const Key('pad-left')));
    expect(screenBottom - pad.bottom, greaterThanOrEqualTo(padBottomGap));
    expect(padBottomGap, greaterThanOrEqualTo(40));
  });

  testWidgets('stores trials in the session', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 8, 9);
    await withClock(Clock.fixed(now), () async {
      final store = SessionStore(await real(t, openTestDb));
      final id = await real(
        t,
        () => store.startSession(
          index: 3,
          localDate: LocalDate(2027, 1, 8),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: 1,
          appVersion: '0.1.0+1',
        ),
      );
      final h = await open(t, store: store, sessionId: id, memory: false);
      await start(t);
      await runAll(t, h);
      await t.pump();
      expect(h.done, 1);
      final p = await real(t, () => store.uploadPayload(id));
      final runs = p['task_runs']! as List<Object?>;
      final run = runs.single! as Map<String, Object?>;
      expect(run['task'], 'choice_rt');
      expect(run['set_id'], 'v1-s03-choice_rt');
      expect(run['interrupted'], false);
      expect(run['restarted'], false);
      expect(run['trials'], hasLength(5));
    });
  });

  group('3b practice and long intro', () {
    const practiceSet = ChoiceRtSet(
      setId: 'v1-s00-choice_rt',
      warmup: [],
      trials: [
        ChoiceRtTrial(side: Side.left, waitMs: 800),
        ChoiceRtTrial(side: Side.right, waitMs: 800),
        ChoiceRtTrial(side: Side.left, waitMs: 800),
      ],
    );

    testWidgets('session 0 records practice phase and plays tones', (t) async {
      phone(t);
      final h = await open(t, session: 0, set: practiceSet);
      await start(t);
      await show(t, h, 800, 1000);
      await press(t, h, Side.left, 1300);
      expect(h.cues.tones, [Tone.correct]);
      await show(t, h, 800, 3000);
      await press(t, h, Side.left, 3300);
      expect(h.cues.tones, [Tone.correct, Tone.wrong]);
      await show(t, h, 800, 5000);
      await t.pump(const Duration(milliseconds: 3000));
      await t.pump();
      expect(h.cues.tones, [Tone.correct, Tone.wrong, Tone.wrong]);
      expect(h.done, 1);
      final tr = h.sink.runs.single.trials;
      expect(tr.map((x) => x.phase), everyElement('practice'));
      expect(tr.last.timedOut, isTrue);
    });

    testWidgets('test trials play no tone', (t) async {
      phone(t);
      final h = await open(t);
      await start(t);
      await show(t, h, 1000, 1000);
      await press(t, h, Side.right, 1300);
      expect(h.cues.tones, isEmpty);
    });

    testWidgets('sessions 0 and 1 use long intro', (t) async {
      phone(t);
      var h = await open(t, session: 1);
      expect(h.cues.played, [Cue.choiceLong]);
      expect(find.byKey(const Key('hand-demo')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      h = await open(t, session: 2);
      expect(h.cues.played, [Cue.choiceIntro]);
      expect(find.byKey(const Key('hand-demo')), findsNothing);
    });

    testWidgets('no restart when not allowed', (t) async {
      phone(t);
      final h = await open(t, allowRestart: false);
      await start(t);
      await show(t, h, 1000, 1000);
      h.task.onInterrupted();
      await t.pump();
      expect(h.sink.runs.single.interrupted, isTrue);
      expect(h.done, 1);
      expect(h.sink.runs, hasLength(1));
    });
  });
}
