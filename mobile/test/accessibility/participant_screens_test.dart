import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/calibration/calibration_screen.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:hatirla/session/home_screen.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/session/session_screen.dart';
import 'package:hatirla/session/simple_screens.dart';
import 'package:hatirla/session/widgets.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_rt.dart';
import '../support/test_db.dart';
import 'audit.dart';
import 'contrast.dart';

/// Küçük telefon (360×640 dp) ve sistemde büyük yazı; uygulama ölçeği 1,3'te keser.
void smallPhone(WidgetTester t) {
  t.view.physicalSize = const Size(360, 640);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

/// Veritabanı işi bitene kadar gerçek zamanda kısa bekler, sonra çizer.
Future<void> settleDb(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await t.pump();
}

void screenTest(
  String name,
  Future<Map<Finder, double>?> Function(WidgetTester t, RecordingCuePlayer p)
  open, {
  Cue? cue,
}) => testWidgets(name, (t) async {
  smallPhone(t);
  final semantics = t.ensureSemantics();
  final p = RecordingCuePlayer();
  final sized = await open(t, p);
  expect(p.played, [?cue], reason: 'açılışta çalınan ses');
  expect(audit(t, sized: sized ?? const {}), isEmpty);
  semantics.dispose();
});

const day = 6;
final now = DateTime(2027, 1, day, 9, 40);

Future<SessionStore> storeWith(int index) async {
  final s = SessionStore(await openTestDb());
  await s.startSession(
    index: index,
    localDate: LocalDate(2027, 1, day),
    startedAt: now.toUtc(),
    tzOffsetMinutes: 180,
    gapDays: null,
    appVersion: '1.0.0+1',
    idOverride: 'oturum',
  );
  return s;
}

void main() {
  test('contrast ratio follows WCAG', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.001));
    expect(contrastRatio(Colors.white, Colors.white), 1);
    expect(
      contrastRatio(const Color(0xFF767676), Colors.white),
      closeTo(4.54, 0.01),
    );
  });

  testWidgets('audit sees small, unnamed, pale and written controls', (
    t,
  ) async {
    smallPhone(t);
    final semantics = t.ensureSemantics();
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(
          body: Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: () {},
                  child: const SizedBox(width: 50, height: 90),
                ),
                const Icon(Icons.star, color: Color(0xFFCCCCCC)),
                OutlinedButton(
                  onPressed: null,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFDDDDDD)),
                  ),
                  child: const SizedBox(width: 80, height: 80),
                ),
                const Text('oku', style: TextStyle(color: Color(0xFF888888))),
              ],
            ),
          ),
        ),
      ),
    );
    final kinds = [for (final p in audit(t)) p.split(':').first];
    expect(kinds, [
      'ad',
      'hedef',
      'kontrast', // simge
      'kontrast', // çerçeve
      'kontrast', // yazı
      'yazı',
    ]);
    semantics.dispose();
  });

  Future<Map<Finder, double>?> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(HatirlaApp(home: home));
    await t.pumpAndSettle();
    return null;
  }

  HomeScreen home(ProtocolState s, CuePlayer p) => HomeScreen(
    state: s,
    dotsDone: 3,
    cues: p,
    onStart: () {},
    onUnlock: () {},
  );

  screenTest(
    'home, can start',
    (t, p) => show(t, home(const StartSession(4, 1), p)),
    cue: Cue.homeStart,
  );
  screenTest(
    'home, done today',
    (t, p) => show(t, home(const DoneToday(), p)),
    cue: Cue.doneToday,
  );
  screenTest(
    'protocol finished',
    (t, p) => show(t, ThanksScreen(cue: Cue.allDone, cues: p, onUnlock: () {})),
    cue: Cue.allDone,
  );
  screenTest(
    'device revoked',
    (t, p) => show(
      t,
      RevokedScreen(cue: Cue.contactResearcher, cues: p, onUnlock: () {}),
    ),
    cue: Cue.contactResearcher,
  );

  /// Günlük oturumu açar ve [answers] anahtarlarına sırayla dokunur.
  Future<Map<Finder, double>?> session(
    WidgetTester t,
    RecordingCuePlayer p,
    List<String> answers,
  ) => withClock(Clock.fixed(now), () async {
    final e = await real(t, AppEnv.create);
    await t.pumpWidget(
      HatirlaApp(
        home: SessionScreen(
          app: e.app,
          rt: ManualRtClock(),
          start: const StartSession(4, 1),
          cues: p,
          keepScreenOn: (_) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    for (final key in answers) {
      p.played.clear();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }
    return null;
  });

  testWidgets('faces are named, and named the right way round', (t) async {
    final semantics = t.ensureSemantics();
    for (final (happyIsHigh, first, last) in [
      (true, 'Çok kötü', 'Çok iyi'),
      (false, 'Hiç yorgun değil', 'Çok yorgun'),
    ]) {
      await show(
        t,
        Scaffold(
          body: FaceScale(onSelected: (_) {}, happyIsHigh: happyIsHigh),
        ),
      );
      expect(t.getSemantics(find.byKey(const Key('face-1'))).label, first);
      expect(t.getSemantics(find.byKey(const Key('face-5'))).label, last);
    }
    semantics.dispose();
  });

  screenTest('sleep question', (t, p) => session(t, p, []), cue: Cue.qSleep);
  screenTest(
    'fatigue question',
    (t, p) => session(t, p, ['face-4']),
    cue: Cue.qFatigue,
  );
  screenTest(
    'alone question',
    (t, p) => session(t, p, ['face-4', 'face-2']),
    cue: Cue.qAlone,
  );
  screenTest(
    'session thanks',
    (t, p) => session(t, p, ['face-4', 'face-2', 'alone']),
    cue: Cue.sessionThanks,
  );

  screenTest('calibration', (t, p) async {
    final store = await real(t, () => storeWith(0));
    return show(
      t,
      CalibrationScreen(
        store: store,
        sessionId: 'oturum',
        cues: p,
        rt: ManualRtClock(),
        measure: () async => const [16.7, 16.7],
        onDone: () {},
      ),
    );
  }, cue: Cue.calibIntro);

  /// [n]. görevin giriş ekranı; [running] ise başlatılmış hali.
  Future<void> task(
    WidgetTester t,
    RecordingCuePlayer p,
    int index,
    int n, {
    Duration? running,
  }) async {
    final (store, lib) = await real(
      t,
      () async =>
          (await storeWith(index), await StimulusLibrary.load(rootBundle)),
    );
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(
          body: SafeArea(
            child: dailyTasks(lib, index)[n].build(
              TaskStepContext(
                store: store,
                sessionId: 'oturum',
                sessionIndex: index,
                cues: p,
                rt: ManualRtClock(),
                priorAttempts: 0,
                done: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    if (running == null) return;
    await t.tap(find.byKey(const Key('task-start')));
    await settleDb(t);
    p.played.clear();
    await t.pump(running);
    await t.pump();
  }

  const tasks = ['object location', 'flanker', 'choice rt', 'spatial span'];
  const long = [Cue.objectLong, Cue.flankerLong, Cue.choiceLong, Cue.spanLong];
  const short = [
    Cue.objectIntro,
    Cue.flankerIntro,
    Cue.choiceIntro,
    Cue.spanIntro,
  ];
  for (var n = 0; n < 4; n++) {
    screenTest('${tasks[n]} intro, practice tour', (t, p) async {
      await task(t, p, 0, n);
      return null;
    }, cue: long[n]);
    screenTest('${tasks[n]} intro, daily', (t, p) async {
      await task(t, p, 3, n);
      return null;
    }, cue: short[n]);
  }

  Finder keyStarts(String prefix) => find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> && key.value.startsWith(prefix);
  }, description: '$prefix*');

  screenTest('object location grid', (t, p) async {
    await task(t, p, 3, 0, running: const Duration(milliseconds: 100));
    expect(keyStarts('object-cell-'), findsNWidgets(16));
    return {keyStarts('object-cell-'): minTarget};
  });
  for (final (n, name) in [(1, 'flanker'), (2, 'choice rt')]) {
    screenTest('$name response buttons', (t, p) async {
      await task(t, p, 3, n, running: const Duration(milliseconds: 600));
      expect(keyStarts('pad-'), findsNWidgets(2));
      return {keyStarts('pad-'): minResponseTarget};
    });
  }
  screenTest('spatial span squares', (t, p) async {
    await task(t, p, 3, 3, running: const Duration(milliseconds: 100));
    expect(keyStarts('span-square-'), findsWidgets);
    return {keyStarts('span-square-'): minTarget};
  });
}
