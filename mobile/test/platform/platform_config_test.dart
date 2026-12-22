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

  group('iOS', () {
    test('documents folder holding the database is excluded from backup', () {
      final delegate = read('ios/Runner/AppDelegate.swift');
      expect(delegate, contains('.documentDirectory'));
      expect(delegate, contains('isExcludedFromBackup = true'));
    });
  });

  test('CI builds the Android app', () {
    expect(
      read('../.github/workflows/mobile.yml'),
      contains('flutter build apk'),
    );
  });
}
