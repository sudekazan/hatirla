import 'dart:math';

import 'package:clock/clock.dart';

import '../net/api_client.dart';
import '../protocol/protocol.dart';
import 'session_store.dart';
import 'settings_store.dart';

/// [attempts]. başarısız denemeden sonraki bekleme: 1 dk, 2 dk, 4 dk ... en fazla 6 sa.
Duration retryDelay(int attempts) {
  const cap = Duration(hours: 6);
  final exp = max(0, attempts - 1);
  if (exp >= 9) return cap; // 2^9 dk > 6 sa
  final d = Duration(minutes: 1 << exp);
  return d > cap ? cap : d;
}

enum UploadRunResult {
  /// Gönderilecek oturum yoktu.
  idle,

  /// Sıradaki bütün oturumlar işlendi (gönderildi ya da kalıcı hata aldı).
  allSent,

  /// Geçici hata; kalanlar daha sonra denenecek.
  someLeft,

  /// Cihaz iptal edildi ya da katılımcı ayrıldı; gönderim durdu.
  stopped,
}

/// Kuyruktaki oturumları sırayla sunucuya gönderir.
class Uploader {
  Uploader(this.store, this.settings, this.api);

  final SessionStore store;
  final SettingsStore settings;
  final ApiClient api;

  Future<UploadRunResult>? _running;

  /// Aynı anda tek çalışma: devam eden varsa onun sonucunu döner.
  Future<UploadRunResult> runOnce() {
    final running = _running;
    if (running != null) return running;
    final f = _run().whenComplete(() => _running = null);
    _running = f;
    return f;
  }

  Future<UploadRunResult> _run() async {
    if (await settings.getDeviceRevoked()) return UploadRunResult.stopped;
    final due = await store.dueUploads(clock.now());
    if (due.isEmpty) return UploadRunResult.idle;
    for (final id in due) {
      try {
        await api.uploadSession(await store.uploadPayload(id));
        final now = clock.now();
        await store.markSent(id, now);
        await settings.setLastSentAt(now);
      } on ApiException catch (e) {
        final status = e.status;
        if (status == 401) {
          await settings.setDeviceRevoked(true);
          return UploadRunResult.stopped;
        }
        if (status == 403 && e.code == 'participant_withdrawn') {
          await settings.setStatus(ParticipantStatus.withdrawn);
          return UploadRunResult.stopped;
        }
        // Kalıcı yalnızca: 409, 422 ya da API'nin kendi hata kodunu taşıyan 4xx.
        // Vekil sunucu sayfaları, yönlendirmeler ve bozuk gövdeler geçici sayılır.
        final permanent =
            status == 409 ||
            status == 422 ||
            (status != null &&
                status >= 400 &&
                status < 500 &&
                status != 429 &&
                status != 426 &&
                !e.code.startsWith('http_'));
        if (!permanent) {
          if (status == 426) await settings.setUpdateRequired(true);
          final attempts = await store.attemptsOf(id) + 1;
          await store.markRetry(
            id,
            next: clock.now().add(retryDelay(attempts)),
            attempts: attempts,
            error: e.code,
          );
          return UploadRunResult.someLeft;
        }
        // Kalıcı hata: veri saklanır, otomatik yeniden denenmez.
        await store.markFailed(id, e.code);
      }
    }
    return UploadRunResult.allSent;
  }
}
