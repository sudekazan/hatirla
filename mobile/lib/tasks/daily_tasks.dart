import '../protocol/protocol.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'choice_rt_task.dart';
import 'flanker_task.dart';

/// Oturumun görevleri, sırasıyla (tasarım Bölüm 7.2; 3a: oklu dikkat, seçimli tepki).
///
/// Oturum 0 kurulumda yapılır; oturum 15'in görevi 3b'de eklenir.
List<TaskStep> dailyTasks(StimulusLibrary lib, int index) {
  if (index < 1 || index > lastDailySession) return const [];
  final s = lib.session(index);
  return [FlankerTask(s.flanker!), ChoiceRtTask(s.choiceRt!)];
}
