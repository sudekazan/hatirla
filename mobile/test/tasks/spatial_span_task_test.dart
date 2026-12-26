import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/spatial_span_task.dart';
import 'package:hatirla/tasks/two_choice_task.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

const layout = [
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

const smallSet = SpatialSpanSet(
  setId: 'v1-s03-spatial_span',
  layout: layout,
  sequences: [
    [0, 1],
    [3, 6],
    [8, 1, 4],
    [7, 3, 8],
  ],
);

const practiceSet = SpatialSpanSet(
  setId: 'v1-s00-spatial_span',
  layout: layout,
  sequences: [
    [8, 7],
    [6, 8],
    [1, 7, 3],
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

  final SpatialSpanTask task;
  final MemoryTrialSink sink;
  final ManualRtClock rt;
  final RecordingCuePlayer cues;
  int done = 0;
}

Future<Harness> open(
  WidgetTester t, {
  int session = 3,
  SpatialSpanSet set = smallSet,
}) async {
  final sink = MemoryTrialSink();
  final task = SpatialSpanTask(set, sinkFor: (_) => sink);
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

Finder lit(int i) => find.byKey(Key('span-lit-$i'));
final anyLit = find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('span-lit-'),
);

/// Bir dizinin sunumu; yanıt [at] anında başlar.
Future<void> present(
  WidgetTester t,
  Harness h,
  List<int> seq,
  double at,
) async {
  await t.pump(const Duration(milliseconds: spanGapMs));
  for (var k = 0; k < seq.length; k++) {
    expect(lit(seq[k]), findsOneWidget);
    if (k == seq.length - 1) h.rt.t = at;
    await t.pump(const Duration(milliseconds: spanLitMs));
    if (k < seq.length - 1) {
      expect(anyLit, findsNothing);
      await t.pump(const Duration(milliseconds: spanGapMs));
    }
  }
  await t.pump();
  expect(h.cues.played.last, Cue.spanYourTurn);
}

Future<void> tap(WidgetTester t, Harness h, int i, double at) async {
  h.rt.t = at;
  await t.tapAt(t.getCenter(find.byKey(Key('span-square-$i'))));
  await t.pump();
  await t.pump(const Duration(milliseconds: spanTapLitMs));
}

/// Dizi bitince sıradakine geçmeden önceki bekleme.
Future<void> between(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: spanBetweenMs));
}

void main() {
  testWidgets('presents each square 1000 ms with 500 ms gaps', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    expect(anyLit, findsNothing);
    await t.pump(const Duration(milliseconds: spanGapMs - 1));
    expect(anyLit, findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    expect(lit(0), findsOneWidget);
    await t.pump(const Duration(milliseconds: spanLitMs - 1));
    expect(lit(0), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1));
    expect(anyLit, findsNothing);
    await t.pump(const Duration(milliseconds: spanGapMs));
    expect(lit(1), findsOneWidget);
    expect(h.cues.played.last, isNot(Cue.spanYourTurn));
    await t.pump(const Duration(milliseconds: spanLitMs));
    await t.pump();
    expect(anyLit, findsNothing);
    expect(h.cues.played.last, Cue.spanYourTurn);
  });

  testWidgets('correct taps make a correct trial', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 5000);
    await tap(t, h, 0, 5400);
    expect(h.sink.runs.single.trials, isEmpty);
    await tap(t, h, 1, 5900);
    final tr = h.sink.runs.single.trials.single;
    expect(tr.stimulus, {
      'sequence': [0, 1],
      'length': 2,
    });
    expect(tr.response, {
      'taps': [0, 1],
    });
    expect(tr.correct, isTrue);
    expect(tr.phase, 'test');
    expect(tr.index, 0);
    expect(tr.onsetMs, 5000);
    expect(tr.responseMs, 5900);
    expect(tr.rtMs, 900);
    expect(tr.timedOut, isFalse);
    expect(h.cues.tones, isEmpty);
  });

  testWidgets('wrong order is wrong and does not stop early', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await tap(t, h, 1, 1300);
    expect(h.sink.runs.single.trials, isEmpty);
    await tap(t, h, 0, 1600);
    final tr = h.sink.runs.single.trials.single;
    expect(tr.correct, isFalse);
    expect(tr.response, {
      'taps': [1, 0],
    });
  });

  testWidgets('two wrong at a length ends the task', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await tap(t, h, 1, 1300);
    await tap(t, h, 0, 1600);
    await between(t);
    await present(t, h, [3, 6], 5000);
    await tap(t, h, 3, 5300);
    await tap(t, h, 3, 5600);
    await t.pump();
    expect(h.done, 1);
    expect(h.sink.runs.single.trials, hasLength(2));
    expect(h.sink.runs.single.interrupted, isFalse);
  });

  testWidgets('one correct at a length moves on', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await tap(t, h, 0, 1300);
    await tap(t, h, 1, 1600);
    await between(t);
    await present(t, h, [3, 6], 5000);
    await tap(t, h, 6, 5300);
    await tap(t, h, 3, 5600);
    await between(t);
    await present(t, h, [8, 1, 4], 9000);
    expect(h.done, 0);
    final tr = h.sink.runs.single.trials;
    expect(tr.map((x) => x.correct), [true, false]);
    expect(tr.map((x) => x.index), [0, 1]);
  });

  testWidgets('idle 15 s makes the trial wrong', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await t.pump(const Duration(milliseconds: spanIdleTimeoutMs - 1));
    expect(h.sink.runs.single.trials, isEmpty);
    await t.pump(const Duration(milliseconds: 1));
    final tr = h.sink.runs.single.trials.single;
    expect(tr.timedOut, isTrue);
    expect(tr.correct, isFalse);
    expect(tr.response, {'taps': <int>[]});
  });

  testWidgets('idle timer restarts after each tap', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await t.pump(const Duration(milliseconds: 10000));
    await tap(t, h, 0, 11000);
    await t.pump(const Duration(milliseconds: 10000));
    expect(h.sink.runs.single.trials, isEmpty);
    await t.pump(const Duration(milliseconds: 5000));
    final tr = h.sink.runs.single.trials.single;
    expect(tr.timedOut, isTrue);
    expect(tr.response, {
      'taps': [0],
    });
  });

  testWidgets('stops after 120 s when the sequence ends', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    h.rt.t = spanTimeLimitMs + 1.0;
    await tap(t, h, 0, spanTimeLimitMs + 1.0);
    expect(h.done, 0);
    await tap(t, h, 1, spanTimeLimitMs + 300.0);
    await t.pump();
    expect(h.done, 1);
    expect(h.sink.runs.single.trials.single.correct, isTrue);
  });

  testWidgets('taps during presentation are ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await t.pump(const Duration(milliseconds: spanGapMs));
    await t.tapAt(t.getCenter(find.byKey(const Key('span-square-0'))));
    await t.pump();
    await t.pump(const Duration(milliseconds: spanLitMs - spanTapLitMs));
    await t.pump(const Duration(milliseconds: spanTapLitMs));
    await t.pump(const Duration(milliseconds: spanGapMs));
    await t.tapAt(t.getCenter(find.byKey(const Key('span-square-1'))));
    await t.pump();
    h.rt.t = 3000;
    await t.pump(const Duration(milliseconds: spanLitMs));
    await t.pump();
    await tap(t, h, 0, 3300);
    await tap(t, h, 1, 3600);
    expect(h.sink.runs.single.trials.single.response, {
      'taps': [0, 1],
    });
  });

  testWidgets('two pointers count as one tap', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    h.rt.t = 1300;
    final a = await t.startGesture(
      t.getCenter(find.byKey(const Key('span-square-0'))),
      pointer: 1,
    );
    final b = await t.startGesture(
      t.getCenter(find.byKey(const Key('span-square-1'))),
      pointer: 2,
    );
    await a.up();
    await b.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: spanTapLitMs));
    expect(h.sink.runs.single.trials, isEmpty);
    await tap(t, h, 1, 1800);
    expect(h.sink.runs.single.trials.single.response, {
      'taps': [0, 1],
    });
  });

  testWidgets('tapped square lights 200 ms', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    h.rt.t = 1300;
    await t.tapAt(t.getCenter(find.byKey(const Key('span-square-0'))));
    await t.pump();
    expect(lit(0), findsOneWidget);
    await t.pump(const Duration(milliseconds: spanTapLitMs));
    expect(anyLit, findsNothing);
  });

  testWidgets('session 0 runs all practice sequences with tones', (t) async {
    phone(t);
    final h = await open(t, session: 0, set: practiceSet);
    expect(h.cues.played.first, Cue.spanLong);
    expect(find.byKey(const Key('hand-demo')), findsOneWidget);
    await start(t);
    var now = 1000.0;
    for (final seq in practiceSet.sequences) {
      await present(t, h, seq, now);
      for (var k = 0; k < seq.length; k++) {
        await tap(t, h, seq.first == 0 ? 2 : 0, now += 300);
      }
      await between(t);
      now += 5000;
    }
    await t.pump();
    expect(h.done, 1);
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(3));
    expect(tr.map((x) => x.phase), everyElement('practice'));
    expect(tr.map((x) => x.correct), everyElement(isFalse));
    expect(h.cues.tones, [Tone.wrong, Tone.wrong, Tone.wrong]);
  });

  testWidgets('practice correct sequence plays correct tone', (t) async {
    phone(t);
    final h = await open(t, session: 0, set: practiceSet);
    await start(t);
    await present(t, h, [8, 7], 1000);
    await tap(t, h, 8, 1300);
    await tap(t, h, 7, 1600);
    expect(h.cues.tones, [Tone.correct]);
  });

  testWidgets('short intro after session 1', (t) async {
    phone(t);
    final h = await open(t, session: 5);
    expect(h.cues.played, [Cue.spanIntro]);
    expect(find.byKey(const Key('hand-demo')), findsNothing);
  });

  testWidgets('interruption restarts once then gives up', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await present(t, h, [0, 1], 1000);
    await tap(t, h, 0, 1300);
    await tap(t, h, 1, 1600);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs.single.interrupted, isTrue);
    expect(find.byKey(const Key('task-start')), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    expect(anyLit, findsNothing);
    expect(h.done, 0);
    await start(t);
    expect(h.sink.runs, hasLength(2));
    expect(h.sink.runs[1].restarted, isTrue);
    await present(t, h, [0, 1], 9000);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs[1].interrupted, isTrue);
    expect(h.done, 1);
  });

  testWidgets('fits 360x640 at text scale 1.3', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t);
    expect(t.takeException(), isNull);
    await start(t);
    expect(t.takeException(), isNull);
    final rects = [
      for (var i = 0; i < 9; i++) t.getRect(find.byKey(Key('span-square-$i'))),
    ];
    for (final r in rects) {
      expect(r.width, greaterThanOrEqualTo(71.99));
      expect(r.height, greaterThanOrEqualTo(71.99));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(360));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.bottom, lessThanOrEqualTo(640));
    }
    for (var i = 0; i < 9; i++) {
      for (var j = i + 1; j < 9; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse, reason: '$i-$j');
      }
    }
  });
}
