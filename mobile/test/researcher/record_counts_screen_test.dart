import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/models.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/researcher/record_counts_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_db.dart';

Future<void> addSession(SessionStore s, int index, int trials) async {
  final start = DateTime.utc(2027, 1, 5 + index, 7);
  final id = await s.startSession(
    index: index,
    localDate: LocalDate(2027, 1, 5 + index),
    startedAt: start,
    tzOffsetMinutes: 180,
    gapDays: null,
    appVersion: '1.0.0+1',
  );
  final run = await s.startTaskRun(
    id,
    task: 'flanker',
    setId: 'v1-s01-flanker',
    startedAt: start,
  );
  for (var i = 0; i < trials; i++) {
    await s.addTrial(
      run,
      TrialRecord(index: i, phase: 'test', stimulus: const {}),
    );
  }
  await s.finishSession(id, endedAt: start, completed: index != 2);
  if (index == 1) await s.markSent(id, start);
  if (index == 2) await s.markFailed(id, 'session_conflict');
}

void main() {
  Future<void> show(
    WidgetTester t,
    Future<void> Function(SessionStore) fill,
  ) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final store = (await t.runAsync(() async {
      final s = SessionStore(await openTestDb());
      await fill(s);
      return s;
    }))!;
    await t.pumpWidget(HatirlaApp(home: RecordCountsScreen(store: store)));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
  }

  testWidgets('record counts screen', (t) async {
    await show(t, (s) async {
      await addSession(s, 0, 5);
      await addSession(s, 1, 7);
    });
    expect(find.text('Kurulum'), findsOneWidget);
    expect(find.text('Oturum 1'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('05.01.2027 · Bekliyor'), findsOneWidget);
    expect(find.text('06.01.2027 · Gönderildi'), findsOneWidget);
    expect(find.text('Toplam: 2 oturum, 12 deneme'), findsOneWidget);
    expect(find.textContaining('K7M4QX'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a failed, unfinished session is shown with its code', (t) async {
    await show(t, (s) => addSession(s, 2, 3));
    expect(find.text('Oturum 2 (yarım)'), findsOneWidget);
    expect(
      find.text('07.01.2027 · Gönderilemedi: session_conflict'),
      findsOneWidget,
    );
    expect(find.text('Toplam: 1 oturum, 3 deneme'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('sixteen sessions fit in a scrolling list', (t) async {
    await show(t, (s) async {
      for (var i = 0; i < 16; i++) {
        await addSession(s, i, 2);
      }
    });
    expect(find.text('Toplam: 16 oturum, 32 deneme'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('no records', (t) async {
    await show(t, (_) async {});
    expect(find.text('Henüz kayıt yok.'), findsOneWidget);
  });
}
