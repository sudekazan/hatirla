import 'package:material_ui/material_ui.dart';

import '../audio/cues.dart';
import '../core/full_screen.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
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

/// Seçimli tepki görevi: daire hangi taraftaysa o taraftaki düğme.
class ChoiceRtTask implements TaskStep {
  ChoiceRtTask(this.set, {this.sinkFor, this.fullScreen = setTaskFullScreen});

  final ChoiceRtSet set;

  /// Testler için; verilmezse denemeler oturum kaydına yazılır.
  final TrialSink Function(TaskStepContext ctx)? sinkFor;

  /// Testler için; gerçekte sistem çubuklarını gizler.
  final Future<void> Function(bool on) fullScreen;

  final _interruptions = ValueNotifier<int>(0);

  @override
  String get task => choiceRtTask;

  @override
  Widget build(TaskStepContext ctx) => TwoChoiceTaskView(
    key: const ValueKey(choiceRtTask),
    warmup: choiceRtTrials(set.warmup),
    trials: choiceRtTrials(set.trials),
    warmupPhase: 'warmup',
    trialPhase: 'test',
    stimulus: choiceRtStimulus,
    sink:
        sinkFor?.call(ctx) ??
        StoreTrialSink(ctx.store, ctx.sessionId, choiceRtTask, set.setId),
    rt: ctx.rt,
    cues: ctx.cues,
    intro: Cue.choiceIntro,
    introIcon: Icons.radio_button_checked,
    priorAttempts: ctx.priorAttempts,
    onDone: ctx.done,
    interruptions: _interruptions,
    fullScreen: fullScreen,
  );

  @override
  void onInterrupted() => _interruptions.value++;
}
