import 'package:material_ui/material_ui.dart';

import '../audio/cues.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'hand_demo.dart';
import 'two_choice_task.dart';

const String flankerTask = 'flanker';

/// Oklardan önceki "+" işaretinin süresi (tasarım Bölüm 8.2).
const int flankerFixationMs = 500;

/// Okların toplam genişliği, ekran genişliğine oranla.
const double flankerRowWidth = 0.7;

/// Oklu dikkat denemelerini ortak motorun biçimine çevirir.
List<TwoChoiceTrial> flankerTrials(List<FlankerTrial> trials) => [
  for (final t in trials)
    TwoChoiceTrial(
      correct: t.target,
      before: const Duration(milliseconds: flankerFixationMs),
      fixation: true,
      after: Duration(milliseconds: t.itiMs),
      stimulus: t.toJson(),
    ),
];

IconData _arrow(Side s) =>
    s == Side.left ? Icons.arrow_back : Icons.arrow_forward;

/// Ortada yatay beş ok; ortadaki hedef yönü gösterir, yan oklar uyumsuzsa terstir.
Widget flankerStimulus(TwoChoiceTrial t) => LayoutBuilder(
  builder: (context, c) {
    final width = c.maxWidth * flankerRowWidth;
    final size = width / 5;
    final congruent = t.stimulus['congruent'] == true;
    final flank = congruent
        ? t.correct
        : (t.correct == Side.left ? Side.right : Side.left);
    final color = Theme.of(context).colorScheme.onSurface;
    return Center(
      child: ExcludeSemantics(
        child: SizedBox(
          key: const Key('flanker-arrows'),
          width: width,
          height: size,
          child: Row(
            children: [
              for (var i = 0; i < 5; i++)
                Icon(
                  _arrow(i == 2 ? t.correct : flank),
                  key: Key('flanker-arrow-$i'),
                  size: size,
                  color: color,
                ),
            ],
          ),
        ),
      ),
    );
  },
);

Widget _demoArrows({required bool highlight}) => Builder(
  builder: (context) {
    final color = Theme.of(context).colorScheme.onSurface;
    const dirs = [Side.right, Side.right, Side.left, Side.right, Side.right];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            decoration: i == 2 && highlight
                ? BoxDecoration(border: Border.all(color: color, width: 3))
                : null,
            child: Icon(_arrow(dirs[i]), size: 36, color: color),
          ),
      ],
    );
  },
);

/// El gösterimi: `→ → ← → →`; el ortadaki oka gider, ok vurgulanır, sonra
/// el sol düğmeye dokunur.
List<DemoStep> flankerDemo() => [
  DemoStep(
    scene: demoPadScene(_demoArrows(highlight: false)),
    hand: const Alignment(0, 0.5),
    duration: const Duration(milliseconds: 1200),
  ),
  DemoStep(
    scene: demoPadScene(_demoArrows(highlight: true)),
    hand: const Alignment(0, 0.05),
    duration: const Duration(milliseconds: 1800),
  ),
  DemoStep(
    scene: demoPadScene(_demoArrows(highlight: true), pressed: Side.left),
    hand: demoPadAt(Side.left),
    press: true,
    duration: const Duration(milliseconds: 1500),
  ),
];

/// Oklu dikkat görevi: ortadaki ok hangi yönü gösteriyorsa o taraftaki düğme.
class FlankerTask implements TaskStep {
  FlankerTask(this.set, {this.sinkFor});

  final FlankerSet set;

  /// Testler için; verilmezse denemeler oturum kaydına yazılır.
  final TrialSink Function(TaskStepContext ctx)? sinkFor;

  final _interruptions = ValueNotifier<int>(0);

  @override
  String get task => flankerTask;

  @override
  Widget build(TaskStepContext ctx) {
    final practice = isPracticeSession(ctx.sessionIndex);
    final long = usesLongIntro(ctx.sessionIndex);
    return TwoChoiceTaskView(
      key: const ValueKey(flankerTask),
      warmup: flankerTrials(set.warmup),
      trials: flankerTrials(set.trials),
      warmupPhase: practice ? 'practice' : 'warmup',
      trialPhase: practice ? 'practice' : 'test',
      feedback: practice,
      allowRestart: ctx.allowRestart,
      demo: long ? flankerDemo() : null,
      stimulus: flankerStimulus,
      sink:
          sinkFor?.call(ctx) ??
          StoreTrialSink(ctx.store, ctx.sessionId, flankerTask, set.setId),
      rt: ctx.rt,
      cues: ctx.cues,
      intro: long ? Cue.flankerLong : Cue.flankerIntro,
      introIcon: Icons.compare_arrows,
      priorAttempts: ctx.priorAttempts,
      onDone: ctx.done,
      interruptions: _interruptions,
    );
  }

  @override
  void onInterrupted() => _interruptions.value++;
}
