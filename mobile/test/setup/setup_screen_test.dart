import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:hatirla/setup/setup_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_practice_task.dart';
import '../support/fake_rt.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

Future<AppEnv> enrolled(WidgetTester t, DateTime now) => real(t, () async {
  final e = await AppEnv.create();
  e.fake.now = () => now.toUtc();
  await withClock(Clock.fixed(now), () => e.enroller.enroll('K7M4QX'));
  await withClock(Clock.fixed(now), e.app.start);
  return e;
});

Future<void> runCalibrationWithoutTaps(WidgetTester t) async {
  await t.tap(find.byKey(const Key('calib-start')));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 3));
  }
  await t.pump(const Duration(seconds: 1));
}

/// Veritabanı işlerinin bitmesini bekler.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
  }
}

Future<void> tapReal(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await settle(t);
}

const names = ['object_location', 'flanker', 'choice_rt', 'spatial_span'];

List<FakePracticeTask> fakeTasks() => [
  for (final n in names) FakePracticeTask(n),
];

Future<void> openSetup(WidgetTester t, AppEnv e) async {
  await t.pumpWidget(
    HatirlaApp(
      home: SetupScreen(
        app: e.app,
        cues: RecordingCuePlayer(),
        rt: FakeRtClock(),
        measure: () async => List.filled(119, 16.667),
        requestNotifications: () async => true,
        practiceTasks: fakeTasks,
      ),
    ),
  );
  await t.pump();
}

Future<void> calibrate(WidgetTester t) async {
  await t.tap(find.byKey(const Key('calibrate')));
  await t.pump();
  await t.pump();
  await runCalibrationWithoutTaps(t);
  await settle(t);
}

String buttonText(WidgetTester t, String key) => t
    .widget<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
    )
    .data!;

void main() {
  testWidgets('after calibration shows practice menu', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      await openSetup(t, e);
      await calibrate(t);
      expect(buttonText(t, 'practice-start'), 'Deneme turunu başlat');
      expect(find.byKey(const Key('setup-finish')), findsOneWidget);
      expect(find.byKey(const Key('practice-full')), findsNothing);
    });
  });

  testWidgets('after a tour the button says repeat', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      await openSetup(t, e);
      await calibrate(t);
      await tapReal(t, 'practice-start');
      for (final n in names) {
        await tapReal(t, 'fake-start-$n');
        await tapReal(t, 'fake-finish-$n');
      }
      expect(buttonText(t, 'practice-start'), 'Deneme turunu tekrarla');
      await tapReal(t, 'setup-finish');
      final rec = (await real(t, e.sessions.records)).single;
      final p = await real(t, () => e.sessions.uploadPayload(rec.id));
      expect((p['task_runs'] as List).map((r) => r['task']), [
        'calibration',
        ...names,
      ]);
      expect(e.app.screen, AppScreen.home);
    });
  });

  testWidgets('practice start is closed when no room is left', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      await openSetup(t, e);
      await calibrate(t);
      for (var tour = 0; tour < 2; tour++) {
        await tapReal(t, 'practice-start');
        for (final n in names) {
          await tapReal(t, 'fake-start-$n');
          await tapReal(t, 'fake-finish-$n');
        }
      }
      // 1 + 4 + 4 = 9 kayıt: üçüncü tura yer yok.
      final b = t.widget<FilledButton>(find.byKey(const Key('practice-start')));
      expect(b.onPressed, isNull);
      expect(find.byKey(const Key('practice-full')), findsOneWidget);
      expect(find.text('Deneme turu için yer kalmadı.'), findsOneWidget);
    });
  });

  testWidgets('resume after calibration opens practice menu', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      final id = await real(t, () async {
        final id = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate.fromDateTime(now),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
          dailyTime: '11:45',
        );
        final c = await e.sessions.startTaskRun(
          id,
          task: 'calibration',
          setId: 'calibration-v1',
          startedAt: now.toUtc(),
        );
        await e.sessions.endTaskRun(c, endedAt: now.toUtc());
        await e.sessions.startTaskRun(
          id,
          task: 'object_location',
          setId: 'v1-s00-object_location',
          startedAt: now.toUtc(),
        );
        await withClock(Clock.fixed(now), e.app.refresh);
        return id;
      });
      expect(e.app.state, isA<ResumeSession>());
      await openSetup(t, e);
      await settle(t);
      expect(find.byKey(const Key('calib-start')), findsNothing);
      expect(find.byKey(const Key('practice-start')), findsOneWidget);
      expect(buttonText(t, 'practice-start'), 'Deneme turunu tekrarla');
      final runs =
          (await real(t, () => e.sessions.uploadPayload(id)))['task_runs']
              as List;
      expect(runs.last['interrupted'], isTrue);
      await tapReal(t, 'setup-finish');
      expect(await real(t, e.settings.getDailyTime), '11:45');
    });
  });

  testWidgets('setup keeps screen on while open', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      final calls = <bool>[];
      await t.pumpWidget(
        HatirlaApp(
          home: SetupScreen(
            app: e.app,
            cues: RecordingCuePlayer(),
            rt: FakeRtClock(),
            requestNotifications: () async => true,
            practiceTasks: () => [],
            keepScreenOn: (on) async => calls.add(on),
          ),
        ),
      );
      await t.pump();
      expect(calls, [true]);
      await t.pumpWidget(const SizedBox());
      expect(calls, [true, false]);
    });
  });

  testWidgets('setup saves session 0 with daily time and calibration', (
    t,
  ) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      expect(e.app.screen, AppScreen.setup);
      var asked = 0;
      await t.pumpWidget(
        HatirlaApp(
          home: SetupScreen(
            app: e.app,
            cues: RecordingCuePlayer(),
            rt: FakeRtClock(),
            measure: () async => List.filled(119, 16.667),
            practiceTasks: () => [],
            requestNotifications: () async {
              asked++;
              return true;
            },
          ),
        ),
      );
      await t.pump();
      expect(find.text('09:30'), findsOneWidget); // sonraki 5 dakika
      await t.tap(find.byKey(const Key('notify')));
      await t.pump();
      expect(asked, 1);
      await t.tap(find.byKey(const Key('calibrate')));
      await t.pump();
      await t.pump();
      await runCalibrationWithoutTaps(t);
      // Deneme turu yapmadan kurulum bitirilebilir.
      expect(find.byKey(const Key('practice-start')), findsOneWidget);
      await tapReal(t, 'setup-finish');
      final rec = (await real(t, e.sessions.records)).single;
      expect((rec.index, rec.completed, rec.finalized), (0, true, true));
      final p = await real(t, () => e.sessions.uploadPayload(rec.id));
      expect(p['session_index'], 0);
      expect(p['gap_days'], isNull);
      expect(p['daily_time'], '09:30');
      expect(p['calibration'], isNotNull);
      expect((p['task_runs'] as List).first['task'], 'calibration');
      expect(await real(t, e.settings.getDailyTime), '09:30');
      expect(e.fake.sessions.containsKey(rec.id), isTrue);
      expect(e.app.state, isA<DoneToday>());
      expect(e.app.screen, AppScreen.home);
    });
  });

  testWidgets('interrupted setup restarts calibration in the same session 0', (
    t,
  ) async {
    phone(t);
    final now = DateTime(2027, 1, 5, 9, 26);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t, now);
      final id = await real(t, () async {
        final id = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate.fromDateTime(now),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
          dailyTime: '09:30',
        );
        await e.sessions.startTaskRun(
          id,
          task: 'calibration',
          setId: 'calibration-v1',
          startedAt: now.toUtc(),
        );
        await withClock(Clock.fixed(now), e.app.refresh);
        return id;
      });
      expect(e.app.state, isA<ResumeSession>());
      await t.pumpWidget(
        HatirlaApp(
          home: SetupScreen(
            app: e.app,
            cues: RecordingCuePlayer(),
            rt: FakeRtClock(),
            measure: () async => List.filled(119, 16.667),
            requestNotifications: () async => true,
            practiceTasks: () => [],
          ),
        ),
      );
      await t.pump();
      await t.tap(find.byKey(const Key('calibrate')));
      await t.pump();
      await t.pump();
      await runCalibrationWithoutTaps(t);
      final records = await real(t, e.sessions.records);
      expect(records.map((r) => r.id), [id]);
      final runs =
          (await real(t, () => e.sessions.uploadPayload(id)))['task_runs']
              as List;
      expect(runs.map((r) => r['restarted']), [false, true]);
      expect((runs.last['trials'] as List), hasLength(12));
    });
  });

  test('next five minutes', () {
    expect(
      nextFiveMinutes(DateTime(2027, 1, 5, 9, 26)),
      const TimeOfDay(hour: 9, minute: 30),
    );
    expect(
      nextFiveMinutes(DateTime(2027, 1, 5, 9, 25)),
      const TimeOfDay(hour: 9, minute: 30),
    );
    expect(
      nextFiveMinutes(DateTime(2027, 1, 5, 23, 58)),
      const TimeOfDay(hour: 0, minute: 0),
    );
    expect(formatHm(const TimeOfDay(hour: 7, minute: 5)), '07:05');
  });
}
