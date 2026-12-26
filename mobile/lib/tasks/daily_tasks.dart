import '../protocol/protocol.dart';
import '../session/session_flow.dart';
import '../stimuli/stimuli.dart';
import 'choice_rt_task.dart';
import 'flanker_task.dart';
import 'object_location_task.dart';
import 'spatial_span_task.dart';

/// Oturumun görevleri, sırasıyla (tasarım Bölüm 7.2, 7.4).
///
/// - Oturum 0 (kurulumdaki deneme turu) ve 1–14: nesne–konum, oklu dikkat,
///   seçimli tepki, uzamsal dizi.
/// - Oturum 15: yalnızca nesne–konum (uyaran dosyasında yalnızca gecikmeli
///   hatırlama vardır).
List<TaskStep> dailyTasks(StimulusLibrary lib, int index) {
  if (index < 0 || index > closingSession) return const [];
  final s = lib.session(index);
  if (index == closingSession) return [ObjectLocationTask(s.objectLocation!)];
  return [
    ObjectLocationTask(s.objectLocation!),
    FlankerTask(s.flanker!),
    ChoiceRtTask(s.choiceRt!),
    SpatialSpanTask(s.spatialSpan!),
  ];
}
