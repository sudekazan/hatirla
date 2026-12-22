import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import 'core/local_date.dart';
import 'data/session_store.dart';
import 'data/settings_store.dart';
import 'data/token_store.dart';
import 'data/uploader.dart';
import 'net/api_client.dart';
import 'notifications/reminder_scheduler.dart';
import 'protocol/protocol.dart';

export 'notifications/reminder_scheduler.dart'
    show ReminderScheduler, NoopReminderScheduler;

enum AppScreen { loading, enroll, setup, home, revoked, thanks }

/// Protokol bittikten kaç gün sonra cihazdaki veri silinir (tasarım Bölüm 10).
const int deleteLocalDataAfterDays = 7;

/// Açılış işleri ve hangi ekranın gösterileceği.
class AppController extends ChangeNotifier {
  AppController({
    required this.sessions,
    required this.settings,
    required this.tokens,
    required this.api,
    required this.uploader,
    required this.reminders,
  });

  final SessionStore sessions;
  final SettingsStore settings;
  final TokenStore tokens;
  final ApiClient api;
  final Uploader uploader;
  final ReminderScheduler reminders;

  AppScreen _screen = AppScreen.loading;
  ProtocolState _state = const NeedsSetup();
  int _dotsDone = 0;

  String? _activeSessionId;

  /// Ekranda açık olan oturum: gece yarısını geçse de yarım sayılıp kapatılmaz.
  String? get activeSessionId => _activeSessionId;

  void sessionOpened(String id) => _activeSessionId = id;

  void sessionClosed(String id) {
    if (_activeSessionId == id) _activeSessionId = null;
  }

  AppScreen get screen => _screen;
  ProtocolState get state => _state;
  int get dotsDone => _dotsDone;

  LocalDate get _today => LocalDate.fromDateTime(clock.now());

  Future<void> start() async {
    if (!await settings.getInstalled()) {
      // Yeni kurulum: iOS anahtar zincirinde eski kurulumdan kalan anahtar silinir.
      await tokens.clear();
      await settings.markInstalled();
    }
    if (await tokens.read() == null) {
      _screen = AppScreen.enroll;
      notifyListeners();
      return;
    }
    // Önce yalnızca yerel veriyle doğru ekran; sunucu işleri sonra.
    await _finalizeStale();
    await _compute();
    notifyListeners();
    try {
      await settings.applyServerState(await api.me(), now: clock.now());
    } on ApiException catch (e) {
      if (e.status == 401) await settings.setDeviceRevoked(true);
      if (e.status == 426) await settings.setUpdateRequired(true);
    } on Object {
      // Beklenmeyen yanıt: yerel veriyle devam edilir.
    }
    await _tolerant(uploader.runOnce);
    await _tolerant(reminders.reschedule);
    await _compute();
    if (await _deleteOldData()) await _compute();
    notifyListeners();
  }

  /// Kayıttan hemen sonra. Kurulum atlanıyorsa (telefon değişimi) bildirim izni burada istenir.
  Future<void> afterEnroll() async {
    await start();
    if (_screen != AppScreen.home) return;
    await _tolerant(reminders.requestPermission);
    await _tolerant(reminders.reschedule);
  }

  /// Bu telefondaki kaydı siler (araştırmacı menüsü). Gönderilmemiş oturum varsa reddedilir.
  Future<bool> resetEnrollment() async {
    if (await sessions.unsentCount() > 0) return false;
    await tokens.clear();
    await sessions.deleteAll();
    await settings.clearEnrollment();
    _state = const NeedsSetup();
    _dotsDone = 0;
    _screen = AppScreen.enroll;
    notifyListeners();
    return true;
  }

  /// Ağ ya da eklenti hatası açılışı durdurmaz.
  Future<void> _tolerant(Future<Object?> Function() f) async {
    try {
      await f();
    } on Object {
      // Bir sonraki açılışta ya da gönderimde yeniden denenir.
    }
  }

  /// Sunucuya sormadan, yerel veriden yeniden hesaplar.
  Future<void> refresh() async {
    if (await tokens.read() == null) {
      _screen = AppScreen.enroll;
    } else {
      await _finalizeStale();
      await _compute();
    }
    notifyListeners();
  }

  Future<void> _finalizeStale() async {
    final now = clock.now();
    for (final id in sessionsToFinalize(
      LocalDate.fromDateTime(now),
      await sessions.records(),
    )) {
      if (id == _activeSessionId) continue;
      await sessions.finalizeStale(id, now: now);
    }
  }

  Future<void> _compute() async {
    final local = await sessions.records();
    final server = await settings.getServerIndices();
    _state = computeProtocolState(
      today: _today,
      local: local,
      serverIndices: server,
      session1Date: await settings.getSession1Date(),
      status: await settings.getStatus(),
    );
    _dotsDone = dailyDoneCount(local, server);
    _screen = await settings.getDeviceRevoked()
        ? AppScreen.revoked
        : switch (_state) {
            Withdrawn() || Finished() || Expired() => AppScreen.thanks,
            NeedsSetup() => AppScreen.setup,
            ResumeSession(index: 0) => AppScreen.setup,
            _ => AppScreen.home,
          };
  }

  /// Protokol bitmiş, her şey gönderilmiş ve son oturumdan 7 gün geçmişse yerel veriyi siler.
  Future<bool> _deleteOldData() async {
    if (_state is! Finished && _state is! Expired && _state is! Withdrawn) {
      return false;
    }
    final local = await sessions.records();
    if (local.isEmpty) return false;
    final summary = await sessions.syncSummary();
    if (summary.pending > 0 || summary.failed.isNotEmpty) return false;
    if (local.any((s) => !s.finalized)) return false;
    final last = local.map((s) => s.localDate).reduce((a, b) => a > b ? a : b);
    if (last.daysUntil(_today) < deleteLocalDataAfterDays) return false;
    await sessions.deleteAll();
    return true;
  }
}
