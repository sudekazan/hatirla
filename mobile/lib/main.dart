import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'app.dart';
import 'app_controller.dart';
import 'audio/cue_player.dart';
import 'audio/cues.dart';
import 'core/full_screen.dart';
import 'data/local_db.dart';
import 'data/session_store.dart';
import 'data/settings_store.dart';
import 'data/token_store.dart';
import 'data/uploader.dart';
import 'enroll/enroll_controller.dart';
import 'enroll/enroll_screen.dart';
import 'net/api_client.dart';
import 'notifications/reminder_scheduler.dart';
import 'session/home_screen.dart';
import 'session/session_flow.dart' show practiceSession;
import 'session/session_screen.dart';
import 'session/simple_screens.dart';
import 'setup/setup_screen.dart';
import 'researcher/researcher_menu.dart';
import 'rt/rt_clock.dart';
import 'stimuli/stimuli.dart';
import 'tasks/daily_tasks.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final package = await PackageInfo.fromPlatform();
  final appVersion = '${package.version}+${package.buildNumber}';
  final db = await openLocalDb();
  final sessions = SessionStore(db);
  final settings = SettingsStore(db);
  final tokens = SecureTokenStore();
  final api = ApiClient(
    baseUrl: checkedApiBase(apiBase, debug: kDebugMode),
    client: http.Client(),
    appVersion: appVersion,
    tokens: tokens,
  );
  final uploader = Uploader(sessions, settings, api);
  final reminders = LocalNotificationScheduler(
    sessions: sessions,
    settings: settings,
  );
  await reminders.init();
  final app = AppController(
    sessions: sessions,
    settings: settings,
    tokens: tokens,
    api: api,
    uploader: uploader,
    reminders: reminders,
  );
  final device = await readDeviceInfo(appVersion);
  final cues = AssetCuePlayer();
  final rt = RtClock();
  final stimuli = await StimulusLibrary.load(rootBundle);

  final enroller = EnrollController(
    api: api,
    tokens: tokens,
    settings: settings,
    deviceInfo: () async => device,
  );

  runApp(
    KeepFullScreen(
      child: HatirlaApp(
        home: _Lifecycle(
          app: app,
          uploader: uploader,
          child: HatirlaRoot(
            app: app,
            screenFor: (context) => switch (app.screen) {
              AppScreen.loading => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              AppScreen.enroll => EnrollScreen(
                controller: enroller,
                onEnrolled: app.afterEnroll,
              ),
              AppScreen.setup => SetupScreen(
                app: app,
                cues: cues,
                rt: rt,
                requestNotifications: reminders.requestPermission,
                practiceTasks: () => dailyTasks(stimuli, practiceSession),
              ),
              AppScreen.home => HomeScreen(
                state: app.state,
                dotsDone: app.dotsDone,
                cues: cues,
                onStart: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SessionScreen(
                      app: app,
                      start: app.state,
                      cues: cues,
                      rt: rt,
                      tasksFor: (i) => dailyTasks(stimuli, i),
                    ),
                  ),
                ),
                onUnlock: () => openResearcherMenu(
                  context,
                  app,
                  deviceModel: device.model,
                  rt: rt,
                  cues: cues,
                ),
              ),
              AppScreen.revoked => RevokedScreen(
                cue: Cue.contactResearcher,
                cues: cues,
                onUnlock: () => openResearcherMenu(
                  context,
                  app,
                  deviceModel: device.model,
                  rt: rt,
                  cues: cues,
                ),
              ),
              AppScreen.thanks => ThanksScreen(
                cue: Cue.allDone,
                cues: cues,
                onUnlock: () => openResearcherMenu(
                  context,
                  app,
                  deviceModel: device.model,
                  rt: rt,
                  cues: cues,
                ),
              ),
            },
          ),
        ),
      ),
    ),
  );
  unawaited(app.start());
}

Future<DeviceInfoPayload> readDeviceInfo(String appVersion) async {
  final plugin = DeviceInfoPlugin();
  if (Platform.isIOS) {
    final i = await plugin.iosInfo;
    return DeviceInfoPayload(
      platform: 'ios',
      osVersion: i.systemVersion,
      model: i.utsname.machine,
      appVersion: appVersion,
    );
  }
  final a = await plugin.androidInfo;
  return DeviceInfoPayload(
    platform: 'android',
    osVersion: a.version.release,
    model: '${a.manufacturer} ${a.model}',
    appVersion: appVersion,
  );
}

/// Ön plana dönüşte ve açıkken 5 dakikada bir gönderim yapar.
class _Lifecycle extends StatefulWidget {
  const _Lifecycle({
    required this.app,
    required this.uploader,
    required this.child,
  });
  final AppController app;
  final Uploader uploader;
  final Widget child;

  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => widget.uploader.runOnce(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.uploader.runOnce().then((_) => widget.app.refresh());
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
