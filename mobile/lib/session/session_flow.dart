import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../data/session_store.dart';
import '../protocol/protocol.dart';
import '../rt/rt_clock.dart';

export '../data/models.dart' show maxTaskAttempts;

/// Bir görevin oturum içindeki çalışması için gerekenler.
class TaskStepContext {
  const TaskStepContext({
    required this.store,
    required this.sessionId,
    required this.sessionIndex,
    required this.cues,
    required this.rt,
    required this.priorAttempts,
    required this.done,
    this.allowRestart = true,
  });

  final SessionStore store;
  final String sessionId;
  final int sessionIndex;
  final CuePlayer cues;

  /// Tepki süresinin tek saati.
  final RtClock rt;

  /// Bu oturumda bu görev için daha önce açılmış (kesilmiş) kayıt sayısı.
  final int priorAttempts;

  /// Görev bitince çağrılır; oturum sıradaki adıma geçer.
  final VoidCallback done;

  /// `false` ise kesilen görev baştan başlatılmaz, bırakılır (deneme turunda
  /// oturumun görev kaydı sınırını aşmamak için).
  final bool allowRestart;
}

/// Kurulum oturumu: görevler alıştırma kipindedir.
const int practiceSession = 0;

bool isPracticeSession(int sessionIndex) => sessionIndex == practiceSession;

/// Oturum 0 ve 1'de uzun yönerge ve el gösterimi (tasarım Bölüm 7.2).
bool usesLongIntro(int sessionIndex) => sessionIndex <= 1;

/// Oturumdaki bir görev (Adım 3'teki dört görev bunu uygular).
abstract class TaskStep {
  /// Sunucudaki görev adı (`flanker`, `choice_rt` ...).
  String get task;

  Widget build(TaskStepContext ctx);

  /// Uygulama görev sürerken arka plana geçti.
  void onInterrupted();
}

sealed class SessionStep {
  const SessionStep();
}

class PreQuestions extends SessionStep {
  const PreQuestions();
}

class RunTask extends SessionStep {
  const RunTask(this.step);
  final TaskStep step;
}

class EndQuestion extends SessionStep {
  const EndQuestion();
}

class Thanks extends SessionStep {
  const Thanks(this.cue);
  final Cue cue;
}

/// Oturumun kalan adımları.
List<SessionStep> stepsFor(
  int index, {
  required bool answered,
  required Set<String> finishedTasks,
  required List<TaskStep> dailyTasks,
  required List<TaskStep> closingTasks,
}) {
  if (index == closingSession) {
    return [
      for (final t in closingTasks)
        if (!finishedTasks.contains(t.task)) RunTask(t),
      const Thanks(Cue.allDone),
    ];
  }
  return [
    if (!answered) const PreQuestions(),
    for (final t in dailyTasks)
      if (!finishedTasks.contains(t.task)) RunTask(t),
    const EndQuestion(),
    const Thanks(Cue.sessionThanks),
  ];
}
