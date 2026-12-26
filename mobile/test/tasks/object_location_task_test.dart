import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/object_location_task.dart';
import 'package:hatirla/tasks/two_choice_task.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

const pairs = [
  ObjectPair(object: 'apple', cell: 5),
  ObjectPair(object: 'ball', cell: 10),
];

const smallSet = ObjectLocationSet(
  setId: 'v1-s03-object_location',
  rows: 4,
  cols: 4,
  pairs: pairs,
  studyOrder: ['apple', 'ball'],
  immediateOrder: ['ball', 'apple'],
  delayedOrder: null,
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

  final ObjectLocationTask task;
  final MemoryTrialSink sink;
  final ManualRtClock rt;
  final RecordingCuePlayer cues;
  int done = 0;
}

Future<Harness> open(
  WidgetTester t, {
  int session = 3,
  ObjectLocationSet set = smallSet,
}) async {
  final sink = MemoryTrialSink();
  final task = ObjectLocationTask(set, sinkFor: (_) => sink);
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

Future<ObjectLocationSet> realSet(WidgetTester t, int session) async {
  final lib = await real(t, () => StimulusLibrary.load(rootBundle));
  return lib.session(session).objectLocation!;
}

Future<void> start(WidgetTester t) async {
  await t.tap(find.byKey(const Key('task-start')));
  await t.pump();
}

final prompt = find.byKey(const Key('object-prompt'));
Finder studied(String name) => find.byKey(Key('object-study-$name'));
Finder cell(int i) => find.byKey(Key('object-cell-$i'));

Future<void> leadIn(WidgetTester t) async {
  await t.pump(objectPartLeadIn);
}

/// Çalışma bölümünü bekleyerek geçer.
Future<void> passStudy(WidgetTester t, int n) async {
  await leadIn(t);
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: objectStudyMs));
    await t.pump(const Duration(milliseconds: objectStudyGapMs));
  }
}

/// Sorulan nesne görünüyorken [c] hücresine [at] anında dokunur ve sıradakine geçer.
Future<void> answer(WidgetTester t, Harness h, int c, double at) async {
  expect(prompt, findsOneWidget);
  h.rt.t = at;
  await t.tapAt(t.getCenter(cell(c)));
  await t.pump();
  await t.pump(const Duration(milliseconds: objectCellLitMs));
  await t.pump(const Duration(milliseconds: objectRecallGapMs));
}

String promptName(WidgetTester t) =>
    (t.widget<KeyedSubtree>(prompt).child.key! as ValueKey<String>).value;

/// Bir hatırlama bölümünü doğru yanıtlarla geçer.
Future<void> recallAll(WidgetTester t, Harness h, ObjectLocationSet set) async {
  await leadIn(t);
  await t.pump();
  for (var i = 0; i < set.pairs.length; i++) {
    await answer(t, h, set.cellOf(promptName(t)), 1000.0 * i);
    await t.pump();
  }
}

void main() {
  testWidgets('session 1 runs study then immediate recall', (t) async {
    phone(t);
    final set = await realSet(t, 1);
    final h = await open(t, session: 1, set: set);
    expect(h.cues.played, [Cue.objectLong]);
    await start(t);
    await passStudy(t, 8);
    await recallAll(t, h, set);
    expect(h.done, 1);
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(16));
    expect(tr.map((x) => x.index), List.generate(16, (i) => i));
    expect(tr.take(8).map((x) => x.phase), everyElement('study'));
    expect(tr.skip(8).map((x) => x.phase), everyElement('immediate_recall'));
    expect(tr.take(8).map((x) => x.stimulus['object']), set.studyOrder);
    expect(tr.skip(8).map((x) => x.stimulus['object']), set.immediateOrder);
    expect(tr.skip(8).map((x) => x.correct), everyElement(isTrue));
  });

  testWidgets('session 2 starts with delayed recall', (t) async {
    phone(t);
    final set = await realSet(t, 2);
    final h = await open(t, session: 2, set: set);
    expect(h.cues.played, [Cue.objectIntro]);
    await start(t);
    expect(h.cues.played.last, Cue.objectRecall);
    await recallAll(t, h, set);
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(8));
    expect(tr.map((x) => x.phase), everyElement('delayed_recall'));
    expect(tr.map((x) => x.stimulus['object']), set.delayedOrder);
    expect(h.cues.played.last, Cue.objectStudy);
    expect(h.done, 0);
  });

  testWidgets('session 15 runs only delayed recall', (t) async {
    phone(t);
    final set = await realSet(t, 15);
    final h = await open(t, session: 15, set: set);
    expect(h.cues.played, [Cue.objectFinal]);
    await start(t);
    await recallAll(t, h, set);
    expect(h.done, 1);
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(8));
    expect(tr.map((x) => x.phase), everyElement('delayed_recall'));
  });

  testWidgets('study shows each object 3000 ms in its cell', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    h.rt.t = 2000;
    await leadIn(t);
    expect(studied('apple'), findsOneWidget);
    expect(t.getRect(cell(5)).contains(t.getCenter(studied('apple'))), isTrue);
    await t.pump(const Duration(milliseconds: objectStudyMs - 1));
    expect(studied('apple'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1));
    expect(studied('apple'), findsNothing);
    await t.pump(const Duration(milliseconds: objectStudyGapMs - 1));
    expect(studied('ball'), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    expect(studied('ball'), findsOneWidget);
    final tr = h.sink.runs.single.trials.first;
    expect(tr.phase, 'study');
    expect(tr.stimulus, {'object': 'apple', 'cell': 5});
    expect(tr.response, isNull);
    expect(tr.correct, isNull);
    expect(tr.onsetMs, 2000);
  });

  testWidgets('recall records cell and placement time', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await passStudy(t, 2);
    h.rt.t = 10000;
    await leadIn(t);
    expect(promptName(t), 'ball');
    await answer(t, h, 10, 10700);
    expect(promptName(t), 'apple');
    await answer(t, h, 0, 12000);
    await t.pump();
    final tr = h.sink.runs.single.trials.skip(2).toList();
    expect(tr[0].phase, 'immediate_recall');
    expect(tr[0].stimulus, {'object': 'ball', 'cell': 10});
    expect(tr[0].response, {'cell': 10});
    expect(tr[0].correct, isTrue);
    expect(tr[0].onsetMs, 10000);
    expect(tr[0].responseMs, 10700);
    expect(tr[0].rtMs, 700);
    expect(tr[0].rawEventMs, isNotNull);
    expect(tr[1].response, {'cell': 0});
    expect(tr[1].correct, isFalse);
    expect(h.done, 1);
    expect(h.cues.tones, isEmpty);
  });

  testWidgets('tapped cell lights 200 ms', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await passStudy(t, 2);
    await leadIn(t);
    h.rt.t = 500;
    await t.tapAt(t.getCenter(cell(3)));
    await t.pump();
    expect(find.byKey(const Key('object-lit-3')), findsOneWidget);
    expect(prompt, findsNothing);
    await t.pump(const Duration(milliseconds: objectCellLitMs));
    expect(find.byKey(const Key('object-lit-3')), findsNothing);
    expect(prompt, findsNothing);
    await t.pump(const Duration(milliseconds: objectRecallGapMs));
    expect(prompt, findsOneWidget);
  });

  testWidgets('recall times out after 20 s', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await passStudy(t, 2);
    await leadIn(t);
    await t.pump(const Duration(milliseconds: objectRecallTimeoutMs - 1));
    expect(h.sink.runs.single.trials, hasLength(2));
    await t.pump(const Duration(milliseconds: 1));
    final tr = h.sink.runs.single.trials.last;
    expect(tr.timedOut, isTrue);
    expect(tr.correct, isFalse);
    expect(tr.response, isNull);
    await t.pump(const Duration(milliseconds: objectRecallGapMs));
    expect(promptName(t), 'apple');
  });

  testWidgets('taps during study are ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await leadIn(t);
    await t.tapAt(t.getCenter(cell(5)));
    await t.pump();
    await t.tapAt(t.getCenter(cell(1)));
    await t.pump();
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(1));
    expect(tr.single.response, isNull);
  });

  testWidgets('second tap on recall is ignored', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await passStudy(t, 2);
    await leadIn(t);
    h.rt.t = 100;
    final a = await t.startGesture(t.getCenter(cell(10)), pointer: 1);
    final b = await t.startGesture(t.getCenter(cell(3)), pointer: 2);
    await a.up();
    await b.up();
    await t.pump();
    await t.tapAt(t.getCenter(cell(7)));
    await t.pump();
    await t.pump(const Duration(milliseconds: objectCellLitMs));
    await t.pump(const Duration(milliseconds: objectRecallGapMs));
    final tr = h.sink.runs.single.trials;
    expect(tr, hasLength(3));
    expect(tr.last.response, {'cell': 10});
    expect(promptName(t), 'apple');
  });

  testWidgets('each part starts with its cue', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    expect(h.cues.played, [Cue.objectIntro, Cue.objectStudy]);
    await t.pump(objectPartLeadIn - const Duration(milliseconds: 1));
    expect(studied('apple'), findsNothing);
    expect(cell(0), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1));
    expect(studied('apple'), findsOneWidget);
    await t.pump(const Duration(milliseconds: objectStudyMs));
    await t.pump(const Duration(milliseconds: objectStudyGapMs));
    await t.pump(const Duration(milliseconds: objectStudyMs));
    await t.pump(const Duration(milliseconds: objectStudyGapMs));
    expect(h.cues.played.last, Cue.objectRecall);
    expect(prompt, findsNothing);
    await leadIn(t);
    expect(prompt, findsOneWidget);
  });

  testWidgets('session 0 is practice with tones', (t) async {
    phone(t);
    final h = await open(t, session: 0);
    expect(h.cues.played.first, Cue.objectLong);
    expect(find.byKey(const Key('hand-demo')), findsOneWidget);
    await start(t);
    await passStudy(t, 2);
    expect(h.cues.tones, isEmpty);
    await leadIn(t);
    await answer(t, h, 10, 1000);
    expect(h.cues.tones, [Tone.correct]);
    await answer(t, h, 0, 2000);
    expect(h.cues.tones, [Tone.correct, Tone.wrong]);
    await t.pump();
    final tr = h.sink.runs.single.trials;
    expect(tr.map((x) => x.phase), everyElement('practice'));
    expect(tr.map((x) => x.stimulus['part']), [
      'study',
      'study',
      'immediate_recall',
      'immediate_recall',
    ]);
    expect(h.done, 1);
  });

  testWidgets('practice timeout plays wrong tone', (t) async {
    phone(t);
    final h = await open(t, session: 0);
    await start(t);
    await passStudy(t, 2);
    await leadIn(t);
    await t.pump(const Duration(milliseconds: objectRecallTimeoutMs));
    expect(h.cues.tones, [Tone.wrong]);
  });

  testWidgets('interruption restarts once then gives up', (t) async {
    phone(t);
    final h = await open(t);
    await start(t);
    await leadIn(t);
    h.task.onInterrupted();
    await t.pump();
    expect(h.sink.runs.single.interrupted, isTrue);
    expect(find.byKey(const Key('task-start')), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    expect(studied('ball'), findsNothing);
    expect(h.done, 0);
    await start(t);
    expect(h.sink.runs, hasLength(2));
    expect(h.sink.runs[1].restarted, isTrue);
    await leadIn(t);
    expect(studied('apple'), findsOneWidget);
    expect(h.sink.runs[1].trials.single.index, 0);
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
    await passStudy(t, 2);
    await leadIn(t);
    expect(t.takeException(), isNull);
    expect(prompt, findsOneWidget);
    final p = t.getRect(prompt);
    for (var i = 0; i < 16; i++) {
      final r = t.getRect(cell(i));
      expect(r.width, greaterThanOrEqualTo(71.99));
      expect(r.height, greaterThanOrEqualTo(71.99));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(360));
      expect(r.bottom, lessThanOrEqualTo(640));
      expect(r.overlaps(p), isFalse);
    }
  });
}
