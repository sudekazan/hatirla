import 'package:hatirla/app_controller.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/data/token_store.dart';
import 'package:hatirla/data/uploader.dart';
import 'package:hatirla/enroll/enroll_controller.dart';
import 'package:hatirla/net/api_client.dart';

import 'fake_server.dart';
import 'test_db.dart';

const testDeviceInfo = DeviceInfoPayload(
  platform: 'android',
  osVersion: '14',
  model: 'Pixel 7',
  appVersion: '0.1.0+1',
);

class CountingReminders implements ReminderScheduler {
  int calls = 0;
  int permissionRequests = 0;
  @override
  Future<void> reschedule() async => calls++;
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }
}

/// Uygulamanın bütün parçaları, sahte sunucu ve bellekteki veritabanıyla.
class AppEnv {
  AppEnv._(
    this.fake,
    this.sessions,
    this.settings,
    this.tokens,
    this.api,
    this.uploader,
    this.reminders,
    this.app,
    this.enroller,
  );

  static Future<AppEnv> create([FakeServer? server]) async {
    final fake = server ?? FakeServer();
    final db = await openTestDb();
    final sessions = SessionStore(db);
    final settings = SettingsStore(db);
    final tokens = MemoryTokenStore();
    final api = ApiClient(
      baseUrl: Uri.parse('https://example.test/api/v1'),
      client: fake.client,
      appVersion: '0.1.0+1',
      tokens: tokens,
    );
    final uploader = Uploader(sessions, settings, api);
    final reminders = CountingReminders();
    final app = AppController(
      sessions: sessions,
      settings: settings,
      tokens: tokens,
      api: api,
      uploader: uploader,
      reminders: reminders,
    );
    final enroller = EnrollController(
      api: api,
      tokens: tokens,
      settings: settings,
      deviceInfo: () async => testDeviceInfo,
    );
    return AppEnv._(
      fake,
      sessions,
      settings,
      tokens,
      api,
      uploader,
      reminders,
      app,
      enroller,
    );
  }

  final FakeServer fake;
  final SessionStore sessions;
  final SettingsStore settings;
  final MemoryTokenStore tokens;
  final ApiClient api;
  final Uploader uploader;
  final CountingReminders reminders;
  final AppController app;
  final EnrollController enroller;
}
