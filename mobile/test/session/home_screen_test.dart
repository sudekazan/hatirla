import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:hatirla/session/home_screen.dart';
import 'package:hatirla/session/simple_screens.dart';
import 'package:hatirla/session/widgets.dart';
import 'package:material_ui/material_ui.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Widget home(ProtocolState s, RecordingCuePlayer p, {VoidCallback? onStart}) =>
    HatirlaApp(
      home: HomeScreen(
        state: s,
        dotsDone: 3,
        cues: p,
        onStart: onStart ?? () {},
        onUnlock: () {},
      ),
    );

void main() {
  testWidgets('home start button is at least 96 dp and plays cue', (t) async {
    phone(t);
    final p = RecordingCuePlayer();
    var started = 0;
    await t.pumpWidget(
      home(const StartSession(4, 1), p, onStart: () => started++),
    );
    await t.pump();
    expect(
      t.getSize(find.byKey(const Key('start'))).height,
      greaterThanOrEqualTo(96),
    );
    expect(
      t.getSize(find.byKey(const Key('replay'))).height,
      greaterThanOrEqualTo(72),
    );
    expect(p.played, [Cue.homeStart]);
    await t.tap(find.byKey(const Key('start')));
    expect(started, 1);
    await t.tap(find.byKey(const Key('replay')));
    expect(p.played, [Cue.homeStart, Cue.homeStart]);
  });

  testWidgets('dots show progress out of 14', (t) async {
    phone(t);
    await t.pumpWidget(home(const StartSession(4, 1), RecordingCuePlayer()));
    final dots = t.widget<DotsRow>(find.byType(DotsRow));
    expect((dots.done, dots.total), (3, 14));
  });

  testWidgets('done today shows no start button', (t) async {
    phone(t);
    final p = RecordingCuePlayer();
    await t.pumpWidget(home(const DoneToday(), p));
    await t.pump();
    expect(find.byKey(const Key('start')), findsNothing);
    expect(find.byType(DotsRow), findsOneWidget);
    expect(p.played, [Cue.doneToday]);
  });

  testWidgets('hidden corner needs 5 seconds', (t) async {
    phone(t);
    var unlocked = 0;
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: HiddenCorner(onUnlock: () => unlocked++),
          ),
        ),
      ),
    );
    final corner = find.byType(HiddenCorner);
    expect(t.getSize(corner), const Size(72, 72));
    var g = await t.startGesture(t.getCenter(corner));
    await t.pump(const Duration(seconds: 4));
    await g.up();
    await t.pump(const Duration(seconds: 2));
    expect(unlocked, 0);
    g = await t.startGesture(t.getCenter(corner));
    await t.pump(const Duration(seconds: 5));
    expect(unlocked, 1);
    await g.up();
  });

  testWidgets('sleep scale puts happy face at 5', (t) async {
    phone(t);
    final picked = <int>[];
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(
          body: FaceScale(onSelected: picked.add, happyIsHigh: true),
        ),
      ),
    );
    final icons = t.widgetList<Icon>(
      find.descendant(of: find.byType(FaceScale), matching: find.byType(Icon)),
    );
    expect(icons.first.icon, Icons.sentiment_very_dissatisfied);
    expect(icons.last.icon, Icons.sentiment_very_satisfied);
    await t.tap(find.byKey(const Key('face-5')));
    expect(picked, [5]);
  });

  testWidgets('fatigue scale puts happy face at 1', (t) async {
    phone(t);
    final picked = <int>[];
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(
          body: FaceScale(onSelected: picked.add, happyIsHigh: false),
        ),
      ),
    );
    final first = t.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('face-1')),
        matching: find.byType(Icon),
      ),
    );
    expect(first.icon, Icons.sentiment_very_satisfied);
    expect(
      t.getSize(find.byKey(const Key('face-1'))).height,
      greaterThanOrEqualTo(96),
    );
    await t.tap(find.byKey(const Key('face-1')));
    expect(picked, [1]);
  });

  testWidgets('end question offers alone and together', (t) async {
    phone(t);
    final picked = <bool>[];
    await t.pumpWidget(
      HatirlaApp(
        home: Scaffold(body: BigIconChoice(onSelected: picked.add)),
      ),
    );
    expect(
      t.getSize(find.byKey(const Key('alone'))).height,
      greaterThanOrEqualTo(96),
    );
    await t.tap(find.byKey(const Key('together')));
    await t.tap(find.byKey(const Key('alone')));
    expect(picked, [false, true]);
  });

  testWidgets('thanks and revoked screens play their cue and have no buttons', (
    t,
  ) async {
    phone(t);
    final p = RecordingCuePlayer();
    await t.pumpWidget(
      HatirlaApp(
        home: ThanksScreen(cue: Cue.allDone, cues: p, onUnlock: () {}),
      ),
    );
    await t.pump();
    await t.pumpWidget(
      HatirlaApp(
        home: RevokedScreen(
          cue: Cue.contactResearcher,
          cues: p,
          onUnlock: () {},
        ),
      ),
    );
    await t.pump();
    expect(p.played, [Cue.allDone, Cue.contactResearcher]);
    expect(find.byType(ButtonStyleButton), findsNothing);
  });

  testWidgets('home stays silent while a session covers it', (t) async {
    phone(t);
    final p = RecordingCuePlayer();
    final state = ValueNotifier<ProtocolState>(const StartSession(4, 1));
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: ValueListenableBuilder<ProtocolState>(
          valueListenable: state,
          builder: (_, s, _) => HomeScreen(
            state: s,
            dotsDone: 3,
            cues: p,
            onStart: () {},
            onUnlock: () {},
          ),
        ),
      ),
    );
    await t.pump();
    expect(p.played, [Cue.homeStart]);
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await t.pumpAndSettle();
    state.value = const ResumeSession('x', 4); // uygulamaya geri dönüş
    await t.pump();
    state.value = const DoneToday(); // oturum bitti
    await t.pump();
    expect(p.played, [Cue.homeStart]);
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(p.played, [Cue.homeStart, Cue.doneToday]);
  });

  testWidgets('double tap on start opens one session', (t) async {
    phone(t);
    var started = 0;
    await t.pumpWidget(
      home(
        const StartSession(4, 1),
        RecordingCuePlayer(),
        onStart: () => started++,
      ),
    );
    await t.pump();
    final c = t.getCenter(find.byKey(const Key('start')));
    await t.tapAt(c);
    await t.pump(const Duration(milliseconds: 80));
    await t.tapAt(c);
    await t.pump(const Duration(seconds: 2));
    expect(started, 1);
    await t.tapAt(c);
    expect(started, 2);
  });
}
