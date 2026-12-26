import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/session/session_screen.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';
import 'package:hatirla/tasks/object_location_task.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_rt.dart';

/// Kendine verilen bağlamı saklayan sahte görev.
class RecordingTask implements TaskStep {
  RecordingTask(this.task);

  @override
  final String task;
  final contexts = <TaskStepContext>[];

  @override
  Widget build(TaskStepContext ctx) {
    contexts.add(ctx);
    return Center(
      child: FilledButton(
        key: Key('done-$task'),
        onPressed: ctx.done,
        child: const Text('bitti'),
      ),
    );
  }

  @override
  void onInterrupted() {}
}

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Kayıtlı, oturum 0'ı dün yapılmış bir uygulama.
Future<AppEnv> ready(DateTime now) async {
  final e = await AppEnv.create();
  e.fake.now = () => now.toUtc();
  await withClock(Clock.fixed(now), () => e.enroller.enroll('K7M4QX'));
  final yesterday = LocalDate.fromDateTime(now).addDays(-1);
  final s0 = await e.sessions.startSession(
    index: 0,
    localDate: yesterday,
    startedAt: now.subtract(const Duration(days: 1)).toUtc(),
    tzOffsetMinutes: 180,
    gapDays: null,
    appVersion: '0.1.0+1',
  );
  await e.sessions.finishSession(
    s0,
    endedAt: now.subtract(const Duration(days: 1)).toUtc(),
    completed: true,
  );
  await withClock(Clock.fixed(now), e.app.start);
  return e;
}

/// Veritabanı işini gerçek zamanda çalıştırır (sahte zamanda beklemez).
Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

Future<AppEnv> readyIn(WidgetTester t, DateTime now) =>
    real(t, () => ready(now));

Future<void> answerAll(WidgetTester t) async {
  await t.tap(find.byKey(const Key('face-4')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('face-2')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('alone')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('full daily session is stored and queued', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      final p = RecordingCuePlayer();
      await real(t, () => e.settings.setPendingDailyTime('10:15'));
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: p,
            keepScreenOn: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(p.played.first, Cue.qSleep);
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      expect(p.played.last, Cue.qFatigue);
      await t.tap(find.byKey(const Key('face-2')));
      await t.pumpAndSettle();
      expect(p.played.last, Cue.qAlone);
      final remindersBefore = e.reminders.calls;
      await t.tap(find.byKey(const Key('alone')));
      await t.pumpAndSettle();
      expect(p.played.last, Cue.sessionThanks);
      final rec = (await real(
        t,
        e.sessions.records,
      )).firstWhere((r) => r.index == 1);
      final payload = await real(t, () => e.sessions.uploadPayload(rec.id));
      expect(
        (
          payload['sleep'],
          payload['fatigue'],
          payload['alone'],
          payload['completed'],
        ),
        (4, 2, true, true),
      );
      expect(payload['gap_days'], 1);
      expect(payload['daily_time'], '10:15');
      expect(await real(t, e.settings.getPendingDailyTime), isNull);
      expect(await real(t, e.settings.getDailyTime), '10:15');
      expect(e.fake.sessions.containsKey(rec.id), isTrue); // uploader çalıştı
      expect(e.reminders.calls, remindersBefore + 1);
      expect(e.app.state, isA<DoneToday>());
      await t.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('answers are saved as soon as they are given', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: RecordingCuePlayer(),
            keepScreenOn: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      final rec = (await real(
        t,
        e.sessions.records,
      )).firstWhere((r) => r.index == 1);
      expect(
        (await real(t, () => e.sessions.uploadPayload(rec.id)))['sleep'],
        4,
      );
      expect(rec.finalized, isFalse);
    });
  });

  testWidgets('session crossing midnight completes normally', (t) async {
    phone(t);
    var now = DateTime(2027, 1, 6, 23, 50);
    await withClock(Clock(() => now), () async {
      final e = await readyIn(t, now);
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: RecordingCuePlayer(),
            keepScreenOn: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      now = DateTime(2027, 1, 7, 0, 10);
      await t.tap(find.byKey(const Key('face-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('alone')));
      await t.pumpAndSettle();
      final rec = (await real(
        t,
        e.sessions.records,
      )).firstWhere((r) => r.index == 1);
      expect(rec.localDate, LocalDate(2027, 1, 6));
      expect((rec.completed, rec.finalized), (true, true));
      // Oturum 1 başladığı güne (6 Ocak) sayılır; 7 Ocak yeni bir gündür.
      final next = e.app.state as StartSession;
      expect((next.index, next.gapDays), (2, 1));
      await t.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('resumed session skips answered questions', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      final id = await real(t, () async {
        final id = await e.sessions.startSession(
          index: 1,
          localDate: LocalDate.fromDateTime(now),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: 1,
          appVersion: '0.1.0+1',
        );
        await e.sessions.setAnswers(id, sleep: 3, fatigue: 3);
        await withClock(Clock.fixed(now), e.app.refresh);
        return id;
      });
      expect(e.app.state, isA<ResumeSession>());
      final p = RecordingCuePlayer();
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: p,
            keepScreenOn: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(p.played.first, Cue.qAlone);
      await t.tap(find.byKey(const Key('together')));
      await t.pumpAndSettle();
      final payload = await real(t, () => e.sessions.uploadPayload(id));
      expect(
        (payload['sleep'], payload['alone'], payload['completed']),
        (3, false, true),
      );
      await t.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('screen stays on during the session', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      final calls = <bool>[];
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: RecordingCuePlayer(),
            keepScreenOn: (on) async => calls.add(on),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(calls, [true]);
      await answerAll(t);
      await t.pumpWidget(const SizedBox());
      expect(calls, [true, false]);
    });
  });

  testWidgets('open session is marked active until the screen closes', (
    t,
  ) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: e.app.state,
            cues: RecordingCuePlayer(),
            keepScreenOn: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      final rec = (await real(
        t,
        e.sessions.records,
      )).firstWhere((r) => r.index == 1);
      expect(e.app.activeSessionId, rec.id);
      await t.pumpWidget(const SizedBox());
      expect(e.app.activeSessionId, isNull);
    });
  });

  testWidgets('session screen passes attempts and index to tasks', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      final id = await real(t, () async {
        final id = await e.sessions.startSession(
          index: 1,
          localDate: LocalDate.fromDateTime(now),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: 1,
          appVersion: '0.1.0+1',
        );
        await e.sessions.setAnswers(id, sleep: 3, fatigue: 2);
        // Uygulama görev sırasında kapanmış: kayıt açık kalmış.
        final run = await e.sessions.startTaskRun(
          id,
          task: 'flanker',
          setId: 'v1-s01-flanker',
          startedAt: now.toUtc(),
        );
        expect(run, isPositive);
        await e.app.refresh();
        return id;
      });
      expect(e.app.state, isA<ResumeSession>());
      final flanker = RecordingTask('flanker');
      final choice = RecordingTask('choice_rt');
      final rt = ManualRtClock();
      final asked = <int>[];
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            start: e.app.state,
            cues: RecordingCuePlayer(),
            rt: rt,
            keepScreenOn: (_) async {},
            tasksFor: (i) {
              asked.add(i);
              return [flanker, choice];
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(asked, [1]);
      final ctx = flanker.contexts.last;
      expect(ctx.sessionId, id);
      expect(ctx.sessionIndex, 1);
      expect(ctx.priorAttempts, 1);
      expect(identical(ctx.rt, rt), isTrue);
      final open = await real(
        t,
        () => e.sessions.db.query('task_runs', where: 'ended_at IS NULL'),
      );
      expect(open, isEmpty);

      await t.tap(find.byKey(const Key('done-flanker')));
      await t.pumpAndSettle();
      expect(choice.contexts.last.priorAttempts, 0);
    });
  });

  Future<(AppEnv, RecordingCuePlayer)> openSession(
    WidgetTester t,
    DateTime now,
  ) async {
    final e = await readyIn(t, now);
    final p = RecordingCuePlayer();
    await t.pumpWidget(
      HatirlaApp(
        home: SessionScreen(
          app: e.app,
          rt: ManualRtClock(),
          start: e.app.state,
          cues: p,
          keepScreenOn: (_) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    return (e, p);
  }

  Future<Map<String, Object?>> payloadOf(WidgetTester t, AppEnv e, int i) =>
      real(t, () async {
        final rec = (await e.sessions.records()).firstWhere(
          (r) => r.index == i,
        );
        return e.sessions.uploadPayload(rec.id);
      });

  Future<void> doubleTap(WidgetTester t, String key) async {
    final c = t.getCenter(find.byKey(Key(key)));
    await t.tapAt(c);
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(c);
    await t.pumpAndSettle();
  }

  testWidgets('double tap on sleep does not also answer fatigue', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final (e, p) = await openSession(t, now);
      await doubleTap(t, 'face-4');
      final payload = await payloadOf(t, e, 1);
      expect((payload['sleep'], payload['fatigue']), (4, null));
      expect(find.byKey(const Key('face-4')), findsOneWidget);
      expect(p.played.last, Cue.qFatigue);
    });
  });

  testWidgets('double tap on fatigue does not also answer alone', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final (e, _) = await openSession(t, now);
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 1));
      final c = t.getCenter(find.byKey(const Key('face-2')));
      await t.tapAt(c);
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(t.getCenter(find.byKey(const Key('alone'))));
      await t.pumpAndSettle();
      final payload = await payloadOf(t, e, 1);
      expect((payload['fatigue'], payload['alone']), (2, null));
      expect(find.byKey(const Key('alone')), findsOneWidget);
    });
  });

  testWidgets('double tap on the last answer still shows thanks', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      await openSession(t, now);
      await t.tap(find.byKey(const Key('face-4')));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(const Key('face-2')));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 1));
      await doubleTap(t, 'alone');
      expect(find.bySemanticsLabel('Teşekkürler'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await t.pump(const Duration(seconds: 10));
    });
  });

  testWidgets('session 15 runs delayed recall then all done', (t) async {
    phone(t);
    final now = DateTime(2027, 1, 6, 9, 40);
    await withClock(Clock.fixed(now), () async {
      final e = await readyIn(t, now);
      final lib = await real(t, () => StimulusLibrary.load(rootBundle));
      final set = lib.session(15).objectLocation!;
      final p = RecordingCuePlayer();
      await t.pumpWidget(
        HatirlaApp(
          home: SessionScreen(
            app: e.app,
            rt: ManualRtClock(),
            start: const StartSession(closingSession, 1),
            cues: p,
            keepScreenOn: (_) async {},
            tasksFor: (i) => dailyTasks(lib, i),
          ),
        ),
      );
      await t.pumpAndSettle();
      // Ön soru yok: doğrudan nesne-konum girişi.
      expect(find.byKey(const Key('face-4')), findsNothing);
      expect(p.played.first, Cue.objectFinal);
      await t.tap(find.byKey(const Key('task-start')));
      await t.pump();
      await t.pump(objectPartLeadIn);
      await t.pump();
      for (var i = 0; i < 8; i++) {
        final prompt = find.byKey(const Key('object-prompt'));
        final name =
            (t.widget<KeyedSubtree>(prompt).child.key! as ValueKey<String>)
                .value;
        await t.tapAt(
          t.getCenter(find.byKey(Key('object-cell-${set.cellOf(name)}'))),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: objectCellLitMs));
        await t.pump(const Duration(milliseconds: objectRecallGapMs));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(p.played.last, Cue.allDone);
      final rec = (await real(
        t,
        e.sessions.records,
      )).firstWhere((r) => r.index == closingSession);
      final payload = await real(t, () => e.sessions.uploadPayload(rec.id));
      expect(payload['completed'], isTrue);
      final runs = payload['task_runs']! as List;
      expect(runs, hasLength(1));
      final run = runs.single as Map;
      expect(run['task'], 'object_location');
      expect(
        (run['trials'] as List).map((x) => (x as Map)['phase']),
        everyElement('delayed_recall'),
      );
    });
  });
}
