import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/local_date.dart';
import '../net/api_client.dart';
import '../protocol/protocol.dart';

/// Anahtar-değer ayarları (katılımcı durumu, günlük saat, PIN özeti...).
class SettingsStore {
  SettingsStore(this.db);

  final Database db;

  Future<String?> _get(String key) async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.single['value'] as String?;
  }

  Future<void> _set(String key, String? value) => value == null
      ? db.delete('settings', where: 'key = ?', whereArgs: [key])
      : db.insert('settings', {
          'key': key,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Uygulama bu kurulumda en az bir kez açıldı mı (veritabanıyla birlikte silinir).
  Future<bool> getInstalled() async => await _get('installed') == '1';
  Future<void> markInstalled() => _set('installed', '1');

  /// Kayıtla ilgili bütün ayarları siler; kurulum işareti kalır.
  Future<void> clearEnrollment() =>
      db.delete('settings', where: 'key != ?', whereArgs: ['installed']);

  Future<ParticipantStatus> getStatus() async {
    final v = await _get('status');
    return v == null ? ParticipantStatus.enrolled : parseStatus(v);
  }

  Future<void> setStatus(ParticipantStatus v) => _set('status', v.name);

  /// Son zamanlama denemesinin sonucu (JSON; sunucuya gönderilmez).
  Future<String?> getRtValidationResult() => _get('rt_validation');
  Future<void> setRtValidationResult(String? v) => _set('rt_validation', v);

  Future<String?> getDailyTime() => _get('daily_time');
  Future<void> setDailyTime(String? v) => _set('daily_time', v);

  /// Araştırmacının seçtiği, henüz sunucuya gitmemiş günlük saat.
  Future<String?> getPendingDailyTime() => _get('pending_daily_time');
  Future<void> setPendingDailyTime(String? v) => _set('pending_daily_time', v);

  Future<LocalDate?> getSession1Date() async {
    final v = await _get('session1_date');
    return v == null ? null : LocalDate.parse(v);
  }

  Future<void> setSession1Date(LocalDate? v) =>
      _set('session1_date', v?.toIso());

  Future<String?> getPinHash() => _get('pin_hash');
  Future<void> setPinHash(String? v) => _set('pin_hash', v);

  Future<Set<int>> getServerIndices() async {
    final v = await _get('server_indices');
    return v == null ? <int>{} : (jsonDecode(v) as List).cast<int>().toSet();
  }

  Future<void> setServerIndices(Set<int> v) =>
      _set('server_indices', jsonEncode((v.toList()..sort())));

  /// Sunucu saati ile telefon saati arasındaki fark (ms), yalnızca bilgi için.
  Future<int> getClockOffsetMs() async =>
      int.parse(await _get('clock_offset_ms') ?? '0');
  Future<void> setClockOffsetMs(int v) => _set('clock_offset_ms', '$v');

  Future<bool> getDeviceRevoked() async => await _get('device_revoked') == '1';
  Future<void> setDeviceRevoked(bool v) =>
      _set('device_revoked', v ? '1' : '0');

  Future<bool> getUpdateRequired() async =>
      await _get('update_required') == '1';
  Future<void> setUpdateRequired(bool v) =>
      _set('update_required', v ? '1' : '0');

  Future<DateTime?> getLastSentAt() async {
    final v = await _get('last_sent_at');
    return v == null ? null : DateTime.parse(v);
  }

  Future<void> setLastSentAt(DateTime? v) =>
      _set('last_sent_at', v?.toUtc().toIso8601String());

  /// Sunucudan gelen durumu yazar. Araştırmacının seçtiği ve henüz gönderilmemiş
  /// günlük saat varsa sunucudaki saat onu ezmez.
  Future<void> applyServerState(ServerState s, {required DateTime now}) async {
    await setStatus(s.status);
    if (await getPendingDailyTime() == null) await setDailyTime(s.dailyTime);
    await setPinHash(s.pinHash);
    await setSession1Date(s.session1Date);
    await setServerIndices(s.completed);
    await setClockOffsetMs(s.serverTime.difference(now).inMilliseconds);
  }
}
