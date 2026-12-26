import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/session/session_flow.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';
import 'package:hatirla/tasks/choice_rt_task.dart';
import 'package:hatirla/tasks/flanker_task.dart';
import 'package:hatirla/tasks/object_location_task.dart';
import 'package:hatirla/tasks/spatial_span_task.dart';
import 'package:material_ui/material_ui.dart';

/// Görevleri ekrandan, her soruda doğru yanıtla bitiren yardımcılar.
///
/// Ekran [poll] aralıklarla izlenir; görev ekranı kaybolunca (oturum sıradaki
/// adıma geçince) yardımcı döner. [maxPolls] sonsuz döngüye karşı sınırdır.
const poll = Duration(milliseconds: 100);
const maxPolls = 20000;

bool _shown(Finder f) => f.evaluate().isNotEmpty;

Future<void> _tapStart(WidgetTester t) async {
  // Görev ekranı veritabanı işinden sonra açılabilir.
  for (var i = 0; i < 20 && !_shown(find.byKey(const Key('task-start'))); i++) {
    await t.pump();
  }
  expect(find.byKey(const Key('task-start')), findsOneWidget);
  await t.tap(find.byKey(const Key('task-start')));
  await t.pump();
  await t.pump();
}

void _guard(int polls, String task) {
  if (polls > maxPolls) fail('$task bitmedi');
}

/// Nesne–konum: çalışma bölümünü bekler, her soruda doğru hücreye dokunur.
Future<void> completeObjectLocation(
  WidgetTester t,
  ObjectLocationSet set,
) async {
  final view = find.byKey(const ValueKey(objectLocationTask));
  final prompt = find.byKey(const Key('object-prompt'));
  await _tapStart(t);
  var polls = 0;
  while (_shown(view)) {
    _guard(++polls, objectLocationTask);
    if (_shown(prompt)) {
      final name =
          (t.widget<KeyedSubtree>(prompt).child.key! as ValueKey<String>).value;
      await t.tapAt(
        t.getCenter(find.byKey(Key('object-cell-${set.cellOf(name)}'))),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: objectCellLitMs));
      await t.pump(const Duration(milliseconds: objectRecallGapMs));
      await t.pump();
    } else {
      await t.pump(poll);
    }
  }
}

/// Oklu dikkat ya da seçimli tepki: her uyaranda doğru düğmeye dokunur.
Future<void> completeTwoChoice(WidgetTester t) async {
  final flanker = find.byKey(const ValueKey(flankerTask));
  final view = _shown(flanker)
      ? flanker
      : find.byKey(const ValueKey(choiceRtTask));
  expect(view, findsOneWidget);
  final middle = find.byKey(const Key('flanker-arrow-2'));
  final circle = find.byKey(const Key('choice-circle'));
  await _tapStart(t);
  var polls = 0;
  while (_shown(view)) {
    _guard(++polls, 'two_choice');
    String? side;
    if (_shown(middle)) {
      side = t.widget<Icon>(middle).icon == Icons.arrow_back ? 'left' : 'right';
    } else if (_shown(circle)) {
      final x = t.getCenter(circle).dx;
      final mid = t.getCenter(find.byType(Scaffold).last).dx;
      side = x < mid ? 'left' : 'right';
    }
    if (side != null) {
      await t.tap(find.byKey(Key('pad-$side')));
      await t.pump();
    }
    await t.pump(poll);
  }
}

/// Uzamsal dizi: dizileri dosyadaki sırayla izler, her birini doğru dokunur.
///
/// Bütün yanıtlar doğru olduğundan görev dizileri sırayla çalıştırır; kaç
/// karenin yandığı sayılır, son kare sönünce yanıt verilir.
Future<void> completeSpatialSpan(
  WidgetTester t,
  SpatialSpanSet set, {
  required bool practice,
}) async {
  final view = find.byKey(const ValueKey(spatialSpanTask));
  Finder lit(int i) => find.byKey(Key('span-lit-$i'));
  int? litNow() {
    for (var i = 0; i < set.layout.length; i++) {
      if (_shown(lit(i))) return i;
    }
    return null;
  }

  await _tapStart(t);
  var seq = 0;
  var seen = 0;
  int? last;
  var polls = 0;
  while (_shown(view)) {
    _guard(++polls, spatialSpanTask);
    expect(seq, lessThan(set.sequences.length));
    final now = litNow();
    if (now != null && last == null) seen++;
    last = now;
    final squares = set.sequences[seq];
    if (seen == squares.length && now == null) {
      for (final s in squares) {
        await t.tap(find.byKey(Key('span-square-$s')));
        await t.pump();
        await t.pump(const Duration(milliseconds: spanTapLitMs));
        await t.pump();
      }
      seq++;
      seen = 0;
      last = null;
    }
    await t.pump(poll);
  }
}

/// [index] oturumunun görevlerini `dailyTasks` sırasıyla bitirir.
Future<void> completeTasks(
  WidgetTester t,
  StimulusLibrary lib,
  int index,
) async {
  final s = lib.session(index);
  for (final task in dailyTasks(lib, index)) {
    switch (task.task) {
      case objectLocationTask:
        await completeObjectLocation(t, s.objectLocation!);
      case flankerTask || choiceRtTask:
        await completeTwoChoice(t);
      case spatialSpanTask:
        await completeSpatialSpan(
          t,
          s.spatialSpan!,
          practice: isPracticeSession(index),
        );
      case final other:
        fail('bilinmeyen görev: $other');
    }
  }
}

/// Oturum ekranındaki bir oturumu baştan sona yapar: sorular, görevler,
/// bitiş sorusu. Teşekkür ekranında döner.
Future<void> completeSession(
  WidgetTester t,
  StimulusLibrary lib,
  int index,
) async {
  // Soru ekranları geçiş animasyonuyla açılır (3a testlerindeki gibi).
  await t.pumpAndSettle();
  if (_shown(find.byKey(const Key('face-4')))) {
    await t.tap(find.byKey(const Key('face-4')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('face-2')));
    await t.pumpAndSettle();
  }
  await completeTasks(t, lib, index);
  await t.pumpAndSettle();
  if (_shown(find.byKey(const Key('alone')))) {
    await t.tap(find.byKey(const Key('alone')));
    await t.pumpAndSettle();
  }
}
