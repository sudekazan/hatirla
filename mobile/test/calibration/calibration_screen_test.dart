import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/calibration/calibration_screen.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

class Env {
  Env(this.store, this.id);
  final SessionStore store;
  final String id;
  final cues = RecordingCuePlayer();
  var done = 0;
}

Future<Env> pumpCalibration(WidgetTester t) async {
  phone(t);
  final env = (await t.runAsync(() async {
    final store = SessionStore(await openTestDb());
    final id = await store.startSession(
      index: 0,
      localDate: LocalDate(2027, 1, 5),
      startedAt: DateTime.utc(2027, 1, 5, 7),
      tzOffsetMinutes: 180,
      gapDays: null,
      appVersion: '0.1.0+1',
    );
    return Env(store, id);
  }))!;
  await t.pumpWidget(
    HatirlaApp(
      home: CalibrationScreen(
        store: env.store,
        sessionId: env.id,
        cues: env.cues,
        rt: FakeRtClock(),
        measure: () async => List.filled(119, 16.667),
        onDone: () => env.done++,
      ),
    ),
  );
  await t.pump();
  await t.pump();
  expect(env.cues.played, [Cue.calibIntro]);
  await t.tap(find.byKey(const Key('calib-start')));
  await t.pump();
  return env;
}

final circle = find.byKey(const Key('calib-circle'));

/// Daire çıkana kadar 10 ms'lik adımlarla ilerler.
Future<void> waitForCircle(WidgetTester t) async {
  for (var i = 0; i < 400 && circle.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 10));
  }
  expect(circle, findsOneWidget);
}

Future<Map<String, Object?>> payload(WidgetTester t, Env e) async =>
    (await t.runAsync(() => e.store.uploadPayload(e.id)))!;

void main() {
  testWidgets('calibration records 12 trials with rt from the same clock', (
    t,
  ) async {
    final e = await pumpCalibration(t);
    for (var i = 0; i < 12; i++) {
      await waitForCircle(t);
      await t.pump(const Duration(milliseconds: 300));
      await t.tapAt(const Offset(40, 600));
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 100));
    expect(e.done, 1);
    expect(e.cues.played.last, Cue.calibDone);
    final p = await payload(t, e);
    expect((p['calibration'] as Map)['frames_measured'], 120);
    final run = (p['task_runs'] as List).single as Map;
    expect(
      (run['task'], run['set_id'], run['restarted']),
      ('calibration', 'calibration-v1', false),
    );
    expect(run['ended_at'], isNotNull);
    final trials = (run['trials'] as List).cast<Map>();
    expect(trials, hasLength(12));
    for (final (i, tr) in trials.indexed) {
      expect(tr['index'], i);
      expect(tr['phase'], 'test');
      expect(tr['stimulus'], {'wait_ms': calibrationWaitsMs[i]});
      expect(tr['response'], {'tap': true});
      expect(tr['correct'], isNull);
      expect(tr['timed_out'], false);
      expect(tr['rt_ms'] as double, closeTo(300, 1));
      expect(tr['raw_event_ms'], isNotNull);
      expect(
        (tr['response_ms'] as double) - (tr['onset_ms'] as double),
        closeTo(300, 1),
      );
    }
  });

  testWidgets('tap before the circle is ignored', (t) async {
    final e = await pumpCalibration(t);
    await t.pump(const Duration(milliseconds: 500));
    expect(circle, findsNothing);
    await t.tapAt(const Offset(40, 600));
    await t.pump();
    await waitForCircle(t);
    await t.pump(const Duration(milliseconds: 250));
    await t.tapAt(const Offset(40, 600));
    await t.pump();
    final trials =
        ((await payload(t, e))['task_runs'] as List).single['trials'] as List;
    expect(trials, hasLength(1));
    expect(trials.single['rt_ms'] as double, closeTo(250, 1));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no tap times out after 3000 ms', (t) async {
    final e = await pumpCalibration(t);
    await waitForCircle(t);
    await t.pump(const Duration(milliseconds: 3000));
    await t.pump();
    expect(circle, findsNothing);
    final trials =
        ((await payload(t, e))['task_runs'] as List).single['trials'] as List;
    expect(trials, hasLength(1));
    expect(
      (
        trials.single['timed_out'],
        trials.single['rt_ms'],
        trials.single['response'],
      ),
      (true, null, null),
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('circle is at least 200 dp', (t) async {
    await pumpCalibration(t);
    await waitForCircle(t);
    expect(t.getSize(circle).width, greaterThanOrEqualTo(200));
    await t.pumpWidget(const SizedBox());
  });
}
