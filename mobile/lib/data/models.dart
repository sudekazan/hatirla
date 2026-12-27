import '../core/local_date.dart';

export '../protocol/protocol.dart' show SessionRecord;

/// Bir denemenin kaydı (sunucudaki `TrialIn`).
class TrialRecord {
  const TrialRecord({
    required this.index,
    required this.phase,
    required this.stimulus,
    this.response,
    this.correct,
    this.onsetMs,
    this.responseMs,
    this.rtMs,
    this.rawEventMs,
    this.timedOut = false,
  });

  final int index;
  final String phase;
  final Map<String, Object?> stimulus;
  final Map<String, Object?>? response;
  final bool? correct;
  final double? onsetMs;
  final double? responseMs;
  final double? rtMs;
  final double? rawEventMs;
  final bool timedOut;
}

/// Ekran kare ölçümünün özeti (sunucudaki `CalibrationIn`).
class CalibrationSummary {
  const CalibrationSummary({
    required this.refreshRateHz,
    required this.frameIntervalMeanMs,
    required this.frameIntervalSdMs,
    required this.frameIntervalMaxMs,
    required this.framesMeasured,
  });

  factory CalibrationSummary.fromJson(Map<String, Object?> j) =>
      CalibrationSummary(
        refreshRateHz: (j['refresh_rate_hz'] as num).toDouble(),
        frameIntervalMeanMs: (j['frame_interval_mean_ms'] as num).toDouble(),
        frameIntervalSdMs: (j['frame_interval_sd_ms'] as num).toDouble(),
        frameIntervalMaxMs: (j['frame_interval_max_ms'] as num).toDouble(),
        framesMeasured: j['frames_measured'] as int,
      );

  final double refreshRateHz;
  final double frameIntervalMeanMs;
  final double frameIntervalSdMs;
  final double frameIntervalMaxMs;
  final int framesMeasured;

  Map<String, Object> toJson() => {
    'refresh_rate_hz': refreshRateHz,
    'frame_interval_mean_ms': frameIntervalMeanMs,
    'frame_interval_sd_ms': frameIntervalSdMs,
    'frame_interval_max_ms': frameIntervalMaxMs,
    'frames_measured': framesMeasured,
  };
}

/// Araştırmacı menüsündeki gönderim özeti.
class SyncSummary {
  const SyncSummary({
    required this.pending,
    required this.failed,
    this.lastSentAt,
    this.lastRetryError,
  });

  final int pending;
  final List<(int index, String code)> failed;
  final DateTime? lastSentAt;

  /// Bekleyen bir oturumun son geçici gönderim hatası (ör. `network`).
  final String? lastRetryError;
}

/// Bir oturumun gönderim durumu.
enum UploadState {
  /// Oturum sürüyor; henüz kuyrukta değil.
  open,
  pending,
  sent,
  failed,
}

/// Telefondaki bir oturumun kayıt sayısı (paneldeki sayıyla karşılaştırılır).
class SessionCount {
  const SessionCount({
    required this.index,
    required this.localDate,
    required this.completed,
    required this.trials,
    required this.state,
    this.error,
  });

  final int index;
  final LocalDate localDate;
  final bool completed;

  /// Alıştırma ve kalibrasyon dahil bütün denemeler.
  final int trials;
  final UploadState state;

  /// Son gönderim hatasının kodu.
  final String? error;
}

/// Bir görev bir oturumda en fazla bu kadar başlatılır (ilk deneme + bir kez baştan).
const int maxTaskAttempts = 2;

/// Bir oturumda en fazla bu kadar görev kaydı olabilir (sunucudaki `MAX_TASK_RUNS`).
const int maxTaskRunsPerSession = 12;

/// Yarım kalan bir oturumun durumu.
class SessionProgress {
  const SessionProgress({
    this.sleep,
    this.fatigue,
    this.alone,
    this.finishedTasks = const {},
  });

  final int? sleep;
  final int? fatigue;
  final bool? alone;
  final Set<String> finishedTasks;
}
