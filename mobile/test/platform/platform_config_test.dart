import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Bu ortamda Android/iOS derlemesi yapılamadığı için yerel bildirim ve
// yedekleme ayarları dosya içeriğinden denetlenir.
String read(String path) => File(path).readAsStringSync();

void main() {
  group('Android', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    final gradle = read('android/app/build.gradle.kts');

    test('scheduled notification receivers are declared', () {
      expect(
        manifest,
        contains(
          'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"',
        ),
      );
      expect(
        manifest,
        contains(
          'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver"',
        ),
      );
      expect(manifest, contains('android.intent.action.BOOT_COMPLETED'));
      expect(manifest, contains('android.intent.action.MY_PACKAGE_REPLACED'));
    });

    test('core library desugaring and compileSdk 37 for notifications', () {
      expect(gradle, contains('isCoreLibraryDesugaringEnabled = true'));
      expect(
        gradle,
        contains(
          'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
        ),
      );
      expect(gradle, contains('compileSdk = 37'));
    });

    test('cloud backup is turned off', () {
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:fullBackupContent="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      final rules = read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      expect(rules, contains('<cloud-backup>'));
      expect(rules, contains('<device-transfer>'));
      expect(
        RegExp('<exclude domain="database"').allMatches(rules),
        hasLength(2),
      );
    });
  });

  test('version is ready for the stores', () {
    expect(
      read('pubspec.yaml'),
      contains(RegExp(r'^version: 1\.0\.0\+[1-9]\d*$', multiLine: true)),
    );
  });

  group('Android release', () {
    final gradle = read('android/app/build.gradle.kts');

    test('no template notes are left', () {
      expect(gradle, isNot(contains('TODO')));
    });

    test('signing comes from key.properties, which stays out of git', () {
      expect(gradle, contains('rootProject.file("key.properties")'));
      expect(
        read('android/.gitignore'),
        contains(RegExp(r'^key\.properties$', multiLine: true)),
      );
    });

    test('notification icon is a white silhouette kept in release builds', () {
      const res = 'android/app/src/main/res';
      final icon = read('$res/drawable/ic_notification.xml');
      expect(
        RegExp('fillColor="([^"]+)"').allMatches(icon).map((m) => m[1]).toSet(),
        {'#FFFFFFFF'},
      );
      expect(read('$res/raw/keep.xml'), contains('@drawable/ic_notification'));
      expect(
        read('lib/notifications/reminder_scheduler.dart'),
        contains("AndroidInitializationSettings('ic_notification')"),
      );
    });
  });

  group('iOS', () {
    final plist = read('ios/Runner/Info.plist');
    final project = read('ios/Runner.xcodeproj/project.pbxproj');

    /// `<key>`den sonraki değer: `<string>x</string>` için `x`, `<false/>` için `false`.
    String? valueOf(String text, String key) {
      final m = RegExp(
        '<key>$key</key>\\s*<(?:string>([^<]*)</string|(true|false)/)>',
      ).firstMatch(text);
      return m?[1] ?? m?[2];
    }

    test('app language and export answer are set', () {
      expect(valueOf(plist, 'CFBundleDevelopmentRegion'), 'tr');
      expect(valueOf(plist, 'ITSAppUsesNonExemptEncryption'), 'false');
      expect(project, contains('developmentRegion = tr;'));
    });

    test('every permission text Apple asks for is present', () {
      expect(valueOf(plist, 'NSCameraUsageDescription'), isNotEmpty);
      // flutter_zxing, image_picker'ı getirir; uygulama fotoğraf seçtirmez ama
      // App Store açıklama yoksa paketi geri çevirir (hata 90683).
      expect(
        valueOf(plist, 'NSPhotoLibraryUsageDescription'),
        contains('fotoğraflarınıza erişmez'),
      );
    });

    test('only iPhone is supported', () {
      expect(
        RegExp('TARGETED_DEVICE_FAMILY = "([^"]+)";')
            .allMatches(project)
            .map((m) => m[1])
            .toSet(),
        {'1'},
      );
    });

    test('privacy manifest is bundled and declares no tracking', () {
      final manifest = read('ios/Runner/PrivacyInfo.xcprivacy');
      expect(valueOf(manifest, 'NSPrivacyTracking'), 'false');
      expect(
        RegExp('<string>(NSPrivacyCollectedDataType(?!Purpose)[^<]+)</string>')
            .allMatches(manifest)
            .map((m) => m[1])
            .toSet(),
        {
          'NSPrivacyCollectedDataTypeHealth',
          'NSPrivacyCollectedDataTypeUserID',
          'NSPrivacyCollectedDataTypeOtherDiagnosticData',
        },
      );
      final resources = project
          .split('/* Begin PBXResourcesBuildPhase section */')[1]
          .split('/* End PBXResourcesBuildPhase section */')[0];
      expect(resources, contains('PrivacyInfo.xcprivacy in Resources'));
    });

    test('documents folder holding the database is excluded from backup', () {
      final delegate = read('ios/Runner/AppDelegate.swift');
      expect(delegate, contains('.documentDirectory'));
      expect(delegate, contains('isExcludedFromBackup = true'));
    });
  });

  test('CI builds both apps', () {
    final ci = read('../.github/workflows/mobile.yml');
    expect(ci, contains('flutter build apk'));
    expect(ci, contains('flutter build appbundle'));
    expect(ci, contains('flutter build ios'));
  });
}
