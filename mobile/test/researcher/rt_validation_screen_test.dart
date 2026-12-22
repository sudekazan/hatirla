import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/researcher/rt_validation_screen.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_rt.dart';
import '../support/test_db.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

/// 32 denemenin hepsini doğru tarafla, her biri 300 + i ms'de yanıtlar.
Future<void> runValidation(WidgetTester t, ManualRtClock rt) async {
  await t.tap(find.byKey(const Key('task-start')));
  await t.pump();
  final trials = validationTrials();
  for (var i = 0; i < trials.length; i++) {
    rt.t = 10000.0 * (i + 1);
    await t.pump(Duration(milliseconds: trials[i].waitMs));
    expect(find.byKey(const Key('choice-circle')), findsOneWidget);
    expect(
      (t.widget(find.byKey(const Key('trial-number'))) as Text).data,
      '${i + 1}',
    );
    rt.t += 300 + i;
    await t.tapAt(t.getCenter(find.byKey(Key('pad-${trials[i].side.name}'))));
    await t.pump();
  }
  await t.pump();
}

void main() {
  test('validation trials are balanced and fixed', () {
    final v = validationTrials();
    expect(v, hasLength(32));
    expect(v.where((x) => x.side == Side.left), hasLength(16));
    expect(v.every((x) => x.waitMs >= 800 && x.waitMs <= 1800), isTrue);
    var run = 1;
    for (var i = 1; i < v.length; i++) {
      run = v[i].side == v[i - 1].side ? run + 1 : 1;
      expect(run, lessThanOrEqualTo(3));
    }
    expect(validationTrials().map((x) => x.waitMs), v.map((x) => x.waitMs));
  });

  testWidgets('validation run records 32 trials in memory and shows table', (
    t,
  ) async {
    phone(t);
    final db = await real(t, openTestDb);
    final rt = ManualRtClock();
    await t.pumpWidget(
      HatirlaApp(
        home: RtValidationScreen(
          rt: rt,
          cues: RecordingCuePlayer(),
          settings: SettingsStore(db),
        ),
      ),
    );
    await t.pump();
    await runValidation(t, rt);
    expect(find.byKey(const Key('rt-table')), findsOneWidget);
    expect(find.byKey(const Key('rt-row-1')), findsOneWidget);
    expect(find.byKey(const Key('rt-row-32')), findsOneWidget);
    expect(find.text('300.0'), findsOneWidget);
    expect(find.text('331.0'), findsOneWidget);
    final runs = await real(t, () => db.query('task_runs'));
    expect(runs, isEmpty);
    final saved = await real(t, SettingsStore(db).getRtValidationResult);
    expect(saved, isNotNull);
    expect(parseRtValidation(saved!).rows, hasLength(32));
    expect(parseRtValidation(saved).rows.first.rtMs, 300.0);
  });

  testWidgets('last result is kept', (t) async {
    phone(t);
    final db = await real(t, openTestDb);
    final settings = SettingsStore(db);
    await real(
      t,
      () => settings.setRtValidationResult(
        encodeRtValidation(
          RtValidationResult(DateTime.utc(2027, 1, 10, 9), const [
            RtValidationRow(trial: 1, side: Side.left, rtMs: 312.25),
            RtValidationRow(trial: 2, side: Side.right, rtMs: null),
          ]),
        ),
      ),
    );
    await t.pumpWidget(
      HatirlaApp(home: RtValidationResultScreen(settings: settings)),
    );
    await t.pump();
    await t.pump();
    expect(find.byKey(const Key('rt-row-2')), findsOneWidget);
    expect(find.text('312.3'), findsOneWidget);
    expect(find.text('zaman aşımı'), findsOneWidget);
  });

  testWidgets('no saved result says so', (t) async {
    phone(t);
    final db = await real(t, openTestDb);
    await t.pumpWidget(
      HatirlaApp(home: RtValidationResultScreen(settings: SettingsStore(db))),
    );
    await t.pump();
    await t.pump();
    expect(find.byKey(const Key('rt-none')), findsOneWidget);
  });
}
