import '../core/local_date.dart';

const int lastDailySession = 14;
const int closingSession = 15;
const int maxProtocolDays = 21;

enum ParticipantStatus { enrolled, active, completed, expired, withdrawn }

ParticipantStatus parseStatus(String s) => ParticipantStatus.values.firstWhere(
  (v) => v.name == s,
  orElse: () => throw ArgumentError.value(s, 's', 'Bilinmeyen durum'),
);

/// Protokol hesabı için bir yerel oturumun özeti.
class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.index,
    required this.localDate,
    required this.completed,
    required this.finalized,
  });

  final String id;
  final int index;
  final LocalDate localDate;
  final bool completed;

  /// Oturum kapandı mı (tamamlandı ya da yarım kaldığı için kapatıldı).
  final bool finalized;
}

sealed class ProtocolState {
  const ProtocolState();
}

class NeedsSetup extends ProtocolState {
  const NeedsSetup();
}

class StartSession extends ProtocolState {
  const StartSession(this.index, this.gapDays);
  final int index;
  final int? gapDays;
}

class ResumeSession extends ProtocolState {
  const ResumeSession(this.id, this.index);
  final String id;
  final int index;
}

class DoneToday extends ProtocolState {
  const DoneToday();
}

class Finished extends ProtocolState {
  const Finished();
}

class Expired extends ProtocolState {
  const Expired();
}

class Withdrawn extends ProtocolState {
  const Withdrawn();
}

/// Bugünden önce başlamış ve kapanmamış oturumların kimlikleri.
List<String> sessionsToFinalize(LocalDate today, List<SessionRecord> local) => [
  for (final s in local)
    if (!s.finalized && s.localDate < today) s.id,
];

/// Ana ekrandaki noktalar: 1–14 arası dolu sıra sayısı.
int dailyDoneCount(List<SessionRecord> local, Set<int> serverIndices) => {
  ...local.map((s) => s.index),
  ...serverIndices,
}.where((i) => i >= 1 && i <= lastDailySession).length;

/// Oturum 1'in günü: sunucunun bildirdiği, yoksa telefondaki oturum 1 kaydı.
/// Hiç internete bağlanmayan katılımcıda da 21 gün sınırı böyle uygulanır.
LocalDate? effectiveSession1Date({
  required LocalDate? server,
  required List<SessionRecord> local,
}) =>
    server ??
    local.where((s) => s.index == 1).map((s) => s.localDate).firstOrNull;

ProtocolState computeProtocolState({
  required LocalDate today,
  required List<SessionRecord> local,
  required Set<int> serverIndices,
  required LocalDate? session1Date,
  required ParticipantStatus status,
}) {
  switch (status) {
    case ParticipantStatus.withdrawn:
      return const Withdrawn();
    case ParticipantStatus.completed:
      return const Finished();
    case ParticipantStatus.expired:
      return const Expired();
    case ParticipantStatus.enrolled:
    case ParticipantStatus.active:
      break;
  }

  final indices = {...local.map((s) => s.index), ...serverIndices};
  if (!indices.contains(0)) return const NeedsSetup();

  for (final s in local) {
    if (!s.finalized && s.localDate == today) {
      return ResumeSession(s.id, s.index);
    }
  }

  if (local.isNotEmpty) {
    final latest = local
        .map((s) => s.localDate)
        .reduce((a, b) => a > b ? a : b);
    if (latest >= today) return const DoneToday();
  }

  final next = indices.reduce((a, b) => a > b ? a : b) + 1;
  if (next > closingSession) return const Finished();

  final previous = local.where((s) => s.index == next - 1);
  final gap = previous.isEmpty
      ? null
      : previous.first.localDate.daysUntil(today);
  if (next == closingSession) return StartSession(closingSession, gap);

  final day1 = effectiveSession1Date(server: session1Date, local: local);
  if (next >= 2 && day1 != null && day1.daysUntil(today) >= maxProtocolDays) {
    return const Expired();
  }
  return StartSession(next, gap);
}
