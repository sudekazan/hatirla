import 'package:material_ui/material_ui.dart';

import '../audio/cues.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'hand_demo.dart';
import 'two_choice_task.dart';

const String choiceRtTask = 'choice_rt';

/// Dairenin çapı (dp).
const double choiceCircleSize = 120;

/// Seçimli tepki denemelerini ortak motorun biçimine çevirir.
List<TwoChoiceTrial> choiceRtTrials(List<ChoiceRtTrial> trials) => [
  for (final t in trials)
    TwoChoiceTrial(
      correct: t.side,
      before: Duration(milliseconds: t.waitMs),
      fixation: false,
      after: Duration.zero,
      stimulus: t.toJson(),
    ),
];

/// Daire, dokunulacak düğmenin üstünde (tasarım Bölüm 8.3).
Widget choiceRtStimulus(TwoChoiceTrial t) => Builder(
  builder: (context) {
    final circle = Container(
      key: const Key('choice-circle'),
      width: choiceCircleSize,
      height: choiceCircleSize,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface,
        shape: BoxShape.circle,
      ),
    );
    // Düğmelerle aynı yatay boşluklar: daire düğmenin tam üstünde durur.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Center(child: t.correct == Side.left ? circle : null),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Center(child: t.correct == Side.right ? circle : null),
          ),
        ],
      ),
    );
  },
);

Widget _demoCircle({required bool show}) => Builder(
  builder: (context) => Row(
    children: [
      const Expanded(child: SizedBox()),
      Expanded(
        child: Center(
          child: show
              ? Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurface,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
      ),
    ],
  ),
);

/// El gösterimi: daire sağda belirir, el sağ düğmeye dokunur.
List<DemoStep> choiceRtDemo() => [
  DemoStep(
    scene: demoPadScene(_demoCircle(show: false)),
    hand: const Alignment(0, 0.5),
    duration: const Duration(milliseconds: 1200),
  ),
  DemoStep(
    scene: demoPadScene(_demoCircle(show: true)),
    hand: const Alignment(0, 0.5),
    duration: const Duration(milliseconds: 600),
  ),
  DemoStep(
    scene: demoPadScene(_demoCircle(show: true), pressed: Side.right),
    hand: demoPadAt(Side.right),
    press: true,
    duration: const Duration(milliseconds: 1500),
  ),
];

/// Seçimli tepki görevi: daire hangi taraftaysa o taraftaki düğme.
class ChoiceRtTask implements TaskStep {
  ChoiceRtTask(this.set, {this.sinkFor});

  final ChoiceRtSet set;

  /// Testler için; verilmezse denemeler oturum kaydına yazılır.
  final TrialSink Function(TaskStepContext ctx)? sinkFor;

  final _interruptions = ValueNotifier<int>(0);

  @override
  String get task => choiceRtTask;

  @override
  Widget build(TaskStepContext ctx) {
    final practice = isPracticeSession(ctx.sessionIndex);
    final long = usesLongIntro(ctx.sessionIndex);
    return TwoChoiceTaskView(
      key: const ValueKey(choiceRtTask),
      warmup: choiceRtTrials(set.warmup),
      trials: choiceRtTrials(set.trials),
      warmupPhase: practice ? 'practice' : 'warmup',
      trialPhase: practice ? 'practice' : 'test',
      feedback: practice,
      allowRestart: ctx.allowRestart,
      demo: long ? choiceRtDemo() : null,
      stimulus: choiceRtStimulus,
      sink:
          sinkFor?.call(ctx) ??
          StoreTrialSink(ctx.store, ctx.sessionId, choiceRtTask, set.setId),
      rt: ctx.rt,
      cues: ctx.cues,
      intro: long ? Cue.choiceLong : Cue.choiceIntro,
      introIcon: Icons.radio_button_checked,
      priorAttempts: ctx.priorAttempts,
      onDone: ctx.done,
      interruptions: _interruptions,
    );
  }

  @override
  void onInterrupted() => _interruptions.value++;
}
