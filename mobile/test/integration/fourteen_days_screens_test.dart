import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:hatirla/session/home_screen.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/session/session_screen.dart';
import 'package:hatirla/setup/setup_screen.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_rt.dart';
import '../support/task_driver.dart';

/// Testteki duvar saati: o günün başlangıcı + sahte zamanın o günden beri
/// ilerlediği süre. Böylece görevlerin zamanlayıcıları gerçek gibi işler.
class DayClock {
  DayClock(this._fake);
  final Clock _fake;
  DateTime _base = DateTime(2027);
  DateTime _mark = DateTime(2027);

  void startDay(DateTime base) {
    _base = base;
    _mark = _fake.now();
  }

  DateTime now() => _base.add(_fake.now().difference(_mark));
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
  }
}

Widget appUnderTest(AppEnv e, StimulusLibrary lib) {
  final cues = RecordingCuePlayer();
  final rt = FakeRtClock();
  final app = e.app;
  return HatirlaApp(
    home: HatirlaRoot(
      app: app,
      screenFor: (context) => switch (app.screen) {
        AppScreen.setup => SetupScreen(
          app: app,
          cues: cues,
          rt: rt,
          measure: () async => List.filled(119, 16.667),
          requestNotifications: () async => true,
          practiceTasks: () => dailyTasks(lib, practiceSession),
          keepScreenOn: (_) async {},
        ),
        AppScreen.home => HomeScreen(
          state: app.state,
          dotsDone: app.dotsDone,
          cues: cues,
          onUnlock: () {},
          onStart: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SessionScreen(
                app: app,
                start: app.state,
                cues: cues,
                rt: rt,
                keepScreenOn: (_) async {},
                tasksFor: (i) => dailyTasks(lib, i),
              ),
            ),
          ),
        ),
        final other => Scaffold(body: Text('$other')),
      },
    ),
  );
}

void main() {
  testWidgets('fourteen days through the screens', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final day = DayClock(clock);
    await withClock(Clock(day.now), () async {
      day.startDay(DateTime(2027, 1, 5, 9, 55));
      final lib = (await t.runAsync(() => StimulusLibrary.load(rootBundle)))!;
      final e = (await t.runAsync(() async {
        final e = await AppEnv.create();
        e.fake.now = () => clock.now().toUtc();
        expect(await e.enroller.enroll('K7M4QX'), isNull);
        await e.app.start();
        return e;
      }))!;
      expect(e.app.screen, AppScreen.setup);
      await t.pumpWidget(appUnderTest(e, lib));
      await t.pump();

      // Kurulum: bildirim, kalibrasyon (dokunmadan), bir deneme turu, bitir.
      await t.tap(find.byKey(const Key('notify')));
      await t.pump();
      await t.tap(find.byKey(const Key('calibrate')));
      await t.pump();
      await t.pump();
      await t.tap(find.byKey(const Key('calib-start')));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(seconds: 3));
        await t.pump(const Duration(seconds: 3));
      }
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      await t.tap(find.byKey(const Key('practice-start')));
      await t.pump();
      await completeTasks(t, lib, practiceSession);
      await settle(t);
      expect(find.text('Deneme turunu tekrarla'), findsOneWidget);
      await t.tap(find.byKey(const Key('setup-finish')));
      await settle(t);
      expect(e.app.screen, AppScreen.home);

      for (var index = 1; index <= closingSession; index++) {
        day.startDay(DateTime(2027, 1, 5 + index, 10));
        await e.app.refresh();
        await t.pump();
        expect(
          e.app.state,
          isA<StartSession>().having((s) => s.index, 'index', index),
        );
        await t.tap(find.byKey(const Key('start')));
        await t.pumpAndSettle();
        await completeSession(t, lib, index);
        await settle(t);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        t.state<NavigatorState>(find.byType(Navigator)).pop();
        await t.pumpAndSettle();
      }

      final bodies = {
        for (final s in e.fake.sessions.values) s['session_index']! as int: s,
      };
      expect(bodies.keys.toList()..sort(), List.generate(16, (i) => i));
      List<Map> runs(int i) => (bodies[i]!['task_runs']! as List).cast<Map>();
      List<Map> trials(Map run) => (run['trials']! as List).cast<Map>();
      Iterable<String> phases(Map run) =>
          trials(run).map((x) => x['phase']! as String);

      for (var i = 0; i <= closingSession; i++) {
        expect(bodies[i]!['completed'], isTrue, reason: 'oturum $i');
        expect(runs(i).length, lessThanOrEqualTo(12), reason: 'oturum $i');
      }

      // Oturum 0: kalibrasyon ve dört alıştırma.
      expect(runs(0).map((r) => r['task']), [
        'calibration',
        'object_location',
        'flanker',
        'choice_rt',
        'spatial_span',
      ]);
      for (final r in runs(0).skip(1)) {
        expect(phases(r), everyElement('practice'), reason: '${r['task']}');
      }

      for (var i = 1; i <= 14; i++) {
        final s = lib.session(i);
        final rs = runs(i);
        expect(rs.map((r) => r['task']), [
          'object_location',
          'flanker',
          'choice_rt',
          'spatial_span',
        ], reason: 'oturum $i');
        expect(
          rs.map((r) => (r['interrupted'], r['restarted'])),
          everyElement((false, false)),
        );
        final ol = rs[0];
        int count(String p) => phases(ol).where((x) => x == p).length;
        expect(
          (count('delayed_recall'), count('study'), count('immediate_recall')),
          (i == 1 ? 0 : 8, 8, 8),
          reason: 'oturum $i',
        );
        final recalls = trials(ol).where((x) => x['phase'] != 'study');
        expect(recalls.map((x) => x['correct']), everyElement(isTrue));

        for (final (run, warmup, test) in [
          (rs[1], s.flanker!.warmup.length, s.flanker!.trials.length),
          (rs[2], s.choiceRt!.warmup.length, s.choiceRt!.trials.length),
        ]) {
          expect(phases(run).where((p) => p == 'warmup').length, warmup);
          expect(phases(run).where((p) => p == 'test').length, test);
          expect(
            trials(run).map((x) => x['correct']),
            everyElement(isTrue),
            reason: 'oturum $i ${run['task']}',
          );
        }

        final span = trials(rs[3]);
        expect(span.map((x) => x['correct']), everyElement(isTrue));
        final longest = span
            .map((x) => (x['stimulus'] as Map)['length']! as int)
            .reduce((a, b) => a > b ? a : b);
        expect(
          longest == 9 || span.length < s.spatialSpan!.sequences.length,
          isTrue,
          reason: 'oturum $i',
        );
      }

      // Oturum 15: yalnızca gecikmeli hatırlama.
      expect(runs(15).map((r) => r['task']), ['object_location']);
      expect(phases(runs(15).single), [
        for (var i = 0; i < 8; i++) 'delayed_recall',
      ]);
    });
  }, timeout: const Timeout(Duration(minutes: 20)));
}
