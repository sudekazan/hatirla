import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/session/session_screen.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';
import 'package:hatirla/tasks/flanker_task.dart';
import 'package:hatirla/tasks/response_pad.dart';
import 'package:hatirla/tasks/two_choice_task.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_rt.dart';
import '../support/test_db.dart';

const smallSet = FlankerSet(
  setId: 'v1-s03-flanker',
  warmup: [
    FlankerTrial(target: Side.left, congruent: true, itiMs: 700),
    FlankerTrial(target: Side.right, congruent: false, itiMs: 900),
  ],
  trials: [
    FlankerTrial(target: Side.right, congruent: true, itiMs: 600),
    FlankerTrial(target: Side.left, congruent: false, itiMs: 1000),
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

  final FlankerTask task;
  final MemoryTrialSink sink;
  final ManualRtClock rt;
  final RecordingCuePlayer cues;
  int done = 0;
}

Future<Harness> open(
  WidgetTester t, {
  int session = 3,
  bool allowRestart = true,
  FlankerSet set = smallSet,
}) async {
  final sink = MemoryTrialSink();
  final task = FlankerTask(set, sinkFor: (_) => sink);
  final h = Harness(task, sink, ManualRtClock(), RecordingCuePlayer());
  final store = SessionStore(await real(t, openTestDb));
  await t.pumpWidget(
    HatirlaApp(
      home: Scaffold(
        body: SafeArea(
          child: task.build(
            TaskStepContext(
              store: store,
              sessionId: 'x',
              sessionIndex: session,
              allowRestart: allowRestart,
              cues: h.cues,
              rt: h.rt,
              priorAttempts: 0,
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

final arrows = find.byKey(const Key('flanker-arrows'));
final fixation = find.byKey(const Key('fixation'));

/// Sabitleme işaretinden sonra oklar [at] anında çizilir.
Future<void> show(WidgetTester t, Harness h, double at) async {
  h.rt.t = at;
  await t.pump(const Duration(milliseconds: flankerFixationMs));
  expect(arrows, findsOneWidget);
}

Future<void> press(WidgetTester t, Harness h, Side side, double at) async {
  h.rt.t = at;
  await t.tapAt(t.getCenter(find.byKey(Key('pad-${side.name}'))));
  await t.pump();
}

List<IconData?> arrowIcons(WidgetTester t) => [
  for (var i = 0; i < 5; i++)
    t.widget<Icon>(find.byKey(Key('flanker-arrow-$i'))).icon,
];

void main() {
  testWidgets('shows fixation then arrows', (t) async {
    phone(t);
    final h = await open(t);
    expect(h.cues.played, [Cue.flankerIntro]);
    await start(t);
    expect(fixation, findsOneWidget);
    expect(arrows, findsNothing);
    await t.pump(const Duration(milliseconds: flankerFixationMs - 1));
    expect(fixation, findsOneWidget);
    expect(arrows, findsNothing);
    h.rt.t = 500;
    await t.pump(const Duration(milliseconds: 1));
    expect(fixation, findsNothing);
    expect(arrows, findsOneWidget);
  });

  testWidgets('arrows match target and congruency', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 500);
    // Uyumlu, hedef sol: beşi de sola.
    expect(arrowIcons(t), List.filled(5, Icons.arrow_back));
    await press(t, h, Side.left, 900);
    await t.pump(const Duration(milliseconds: 700));
    await show(t, h, 3000);
    // Uyumsuz, hedef sağ: ortadaki sağa, diğer dördü sola.
    expect(arrowIcons(t), [
      Icons.arrow_back,
      Icons.arrow_back,
      Icons.arrow_forward,
      Icons.arrow_back,
      Icons.arrow_back,
    ]);
  });

  testWidgets('tap during fixation is ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await t.pump(const Duration(milliseconds: 200));
    expect(fixation, findsOneWidget);
    await press(t, h, Side.left, 200);
    expect(h.sink.runs.single.trials, isEmpty);
    await t.pump(const Duration(milliseconds: 300));
    expect(arrows, findsOneWidget);
  });

  testWidgets('tap during blank interval is ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 500);
    await press(t, h, Side.left, 900);
    expect(h.sink.runs.single.trials, hasLength(1));
    // Boş ekran (700 ms) ve sonraki sabitleme sırasında dokunuşlar sayılmaz.
    await t.pump(const Duration(milliseconds: 300));
    expect(arrows, findsNothing);
    expect(fixation, findsNothing);
    await press(t, h, Side.right, 1200);
    await t.pump(const Duration(milliseconds: 400));
    expect(fixation, findsOneWidget);
    await press(t, h, Side.right, 1600);
    expect(h.sink.runs.single.trials, hasLength(1));
  });

  testWidgets('records warmup then test trials', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    final all = [...smallSet.warmup, ...smallSet.trials];
    for (var i = 0; i < all.length; i++) {
      final base = 10000.0 * (i + 1);
      await show(t, h, base);
      // Üçüncü denemede (uyumlu, sağ) yanlış düğme.
      final side = i == 2 ? Side.left : all[i].target;
      await press(t, h, side, base + 520);
      await t.pump(Duration(milliseconds: all[i].itiMs));
    }
    await t.pump();
    final run = h.sink.runs.single;
    expect(run.interrupted, isFalse);
    expect(h.done, 1);
    expect(run.trials.map((x) => x.phase), [
      'warmup',
      'warmup',
      'test',
      'test',
    ]);
    expect(run.trials[1].stimulus, {
      'target': 'right',
      'congruent': false,
      'iti_ms': 900,
    });
    expect(run.trials[1].response, {'side': 'right'});
    expect(run.trials.map((x) => x.correct), [true, true, false, true]);
    expect(run.trials.map((x) => x.rtMs), List.filled(4, 520.0));
  });

  testWidgets('arrow row spans about 70 percent of width', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await show(t, h, 500);
    final screen = t.view.physicalSize.width / t.view.devicePixelRatio;
    final ratio = t.getSize(arrows).width / screen;
    expect(ratio, inInclusiveRange(0.65, 0.75));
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
    expect(t.takeException(), isNull);
    await show(t, h, 500);
    expect(t.takeException(), isNull);
    for (final side in ['left', 'right']) {
      expect(
        t.getSize(find.byKey(Key('pad-$side'))).height,
        greaterThanOrEqualTo(minResponseButtonHeight),
      );
    }
    final r = t.getRect(arrows);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(360));
    expect(
      r.bottom,
      lessThan(t.getRect(find.byKey(const Key('pad-left'))).top),
    );
  });

  testWidgets('session runs flanker before choice rt', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final lib = await real(t, () => StimulusLibrary.load(rootBundle));
      expect(dailyTasks(lib, 3).map((x) => x.task), ['flanker', 'choice_rt']);
      expect(dailyTasks(lib, 0), isEmpty);
      expect(dailyTasks(lib, 15), isEmpty);

      final e = await real(t, () async {
        final e = await AppEnv.create();
        e.fake.now = () => now.toUtc();
        await withClock(Clock.fixed(now), () => e.enroller.enroll('K7M4QX'));
        final s0 = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate(2027, 1, 5),
          startedAt: DateTime.utc(2027, 1, 5, 7),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          s0,
          endedAt: DateTime.utc(2027, 1, 5, 7, 10),
          completed: true,
        );
        await withClock(Clock.fixed(now), e.app.refresh);
        return e;
      });
      final cues = RecordingCuePlayer();
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            start: e.app.state,
            cues: cues,
            rt: ManualRtClock(),
            keepScreenOn: (_) async {},
            tasksFor: (i) => dailyTasks(lib, i),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('face-2')));
      await t.pumpAndSettle();
      // Oturum 1: uzun yönerge (3b).
      expect(cues.played.last, Cue.flankerLong);
      expect(find.byKey(const Key('task-start')), findsOneWidget);
    });
  });

  group('3b practice and long intro', () {
    const practiceSet = FlankerSet(
      setId: 'v1-s00-flanker',
      warmup: [],
      trials: [
        FlankerTrial(target: Side.left, congruent: true, itiMs: 600),
        FlankerTrial(target: Side.right, congruent: false, itiMs: 600),
        FlankerTrial(target: Side.left, congruent: false, itiMs: 600),
      ],
    );

    testWidgets('session 0 records practice phase and plays tones', (t) async {
      phone(t);
      final h = await open(t, session: 0, set: practiceSet);
      await start(t);
      await show(t, h, 500);
      await press(t, h, Side.left, 900);
      expect(h.cues.tones, [Tone.correct]);
      await t.pump(const Duration(milliseconds: 600));
      await show(t, h, 2000);
      await press(t, h, Side.left, 2400);
      expect(h.cues.tones, [Tone.correct, Tone.wrong]);
      await t.pump(const Duration(milliseconds: 600));
      await show(t, h, 4000);
      await t.pump(const Duration(milliseconds: 3000));
      expect(h.cues.tones, [Tone.correct, Tone.wrong, Tone.wrong]);
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(h.done, 1);
      final tr = h.sink.runs.single.trials;
      expect(tr.map((x) => x.phase), everyElement('practice'));
      expect(tr.last.timedOut, isTrue);
    });

    testWidgets('test trials play no tone', (t) async {
      phone(t);
      final h = await open(t);
      await start(t);
      await show(t, h, 500);
      await press(t, h, Side.right, 900);
      expect(h.sink.runs.single.trials.single.correct, isFalse);
      expect(h.cues.tones, isEmpty);
    });

    testWidgets('sessions 0 and 1 use long intro', (t) async {
      phone(t);
      var h = await open(t, session: 1);
      expect(h.cues.played, [Cue.flankerLong]);
      expect(find.byKey(const Key('hand-demo')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      h = await open(t, session: 2);
      expect(h.cues.played, [Cue.flankerIntro]);
      expect(find.byKey(const Key('hand-demo')), findsNothing);
    });

    testWidgets('no restart when not allowed', (t) async {
      phone(t);
      final h = await open(t, allowRestart: false);
      await start(t);
      await show(t, h, 500);
      h.task.onInterrupted();
      await t.pump();
      expect(h.sink.runs.single.interrupted, isTrue);
      expect(h.done, 1);
      expect(h.sink.runs, hasLength(1));
    });
  });
}
