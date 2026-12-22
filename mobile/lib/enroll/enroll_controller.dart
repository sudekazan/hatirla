import 'package:clock/clock.dart';

import '../data/settings_store.dart';
import '../data/token_store.dart';
import '../net/api_client.dart';
import 'code.dart';

/// Kayıt ekranının mantığı: kodu denetler, sunucuya kaydeder, anahtarı saklar.
class EnrollController {
  EnrollController({
    required this.api,
    required this.tokens,
    required this.settings,
    required this.deviceInfo,
  });

  final ApiClient api;
  final TokenStore tokens;
  final SettingsStore settings;
  final Future<DeviceInfoPayload> Function() deviceInfo;

  /// Başarıda `null`, hatada ekranda gösterilecek Türkçe metin döner.
  Future<String?> enroll(String raw) async {
    final code = normalizeCode(raw);
    if (!isValidCode(code)) return 'Kod 6 karakter olmalı.';
    try {
      final r = await api.enroll(code, await deviceInfo());
      await settings.markInstalled();
      await tokens.write(r.deviceToken);
      await settings.setDeviceRevoked(false);
      await settings.applyServerState(r.state, now: clock.now());
      return null;
    } on ApiException catch (e) {
      return enrollErrorMessage(e);
    }
  }
}
