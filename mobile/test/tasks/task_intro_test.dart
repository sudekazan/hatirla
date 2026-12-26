import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/tasks/hand_demo.dart';
import 'package:hatirla/tasks/task_intro.dart';
import 'package:material_ui/material_ui.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

final demo = [
  const DemoStep(
    scene: Text('A', key: Key('scene-a')),
    hand: Alignment.center,
    duration: Duration(milliseconds: 1000),
  ),
  const DemoStep(
    scene: Text('B', key: Key('scene-b')),
    hand: Alignment.bottomLeft,
    press: true,
    duration: Duration(milliseconds: 1000),
  ),
];

Future<int Function()> open(
  WidgetTester t,
  RecordingCuePlayer cues, {
  List<DemoStep>? steps,
}) async {
  var started = 0;
  await t.pumpWidget(
    HatirlaApp(
      home: Scaffold(
        body: SafeArea(
          child: TaskIntro(
            icon: Icons.grid_on,
            cue: Cue.objectLong,
            cues: cues,
            onStart: () => started++,
            demo: steps,
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return () => started;
}

void main() {
  testWidgets('plays cue on open and on replay', (t) async {
    phone(t);
    final cues = RecordingCuePlayer();
    await open(t, cues);
    expect(cues.played, [Cue.objectLong]);
    await t.tap(find.byKey(const Key('task-replay')));
    await t.pump();
    expect(cues.played, [Cue.objectLong, Cue.objectLong]);
  });

  testWidgets('start calls onStart once', (t) async {
    phone(t);
    final started = await open(t, RecordingCuePlayer());
    await t.tap(find.byKey(const Key('task-start')));
    await t.tap(find.byKey(const Key('task-start')), warnIfMissed: false);
    await t.pump();
    expect(started(), 1);
  });

  testWidgets('long intro fits 360x640 at text scale 1.3', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await open(t, RecordingCuePlayer(), steps: demo);
    expect(t.takeException(), isNull);
    final start = find.byKey(const Key('task-start'));
    expect(start, findsOneWidget);
    final r = t.getRect(start);
    expect(r.height, greaterThanOrEqualTo(72));
    expect(r.bottom, lessThanOrEqualTo(640));
    expect(find.byKey(const Key('hand-demo')), findsOneWidget);
  });

  testWidgets('demo plays once and stops on last step', (t) async {
    phone(t);
    await open(t, RecordingCuePlayer(), steps: demo);
    expect(find.byKey(const Key('scene-a')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const Key('scene-b')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1000));
    await t.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('scene-b')), findsOneWidget);
    expect(find.byKey(const Key('scene-a')), findsNothing);
    await t.tap(find.byKey(const Key('task-replay')));
    await t.pump();
    expect(find.byKey(const Key('scene-a')), findsOneWidget);
  });

  testWidgets('without demo shows the big icon', (t) async {
    phone(t);
    await open(t, RecordingCuePlayer());
    expect(find.byIcon(Icons.grid_on), findsOneWidget);
    expect(find.byKey(const Key('hand-demo')), findsNothing);
  });
}
