import 'package:wakelock_plus/wakelock_plus.dart';

/// Ekranı açık tutar; eklenti yoksa (testler) sessizce geçer.
Future<void> keepScreenOnWithWakelock(bool on) async {
  try {
    await WakelockPlus.toggle(enable: on);
  } on Object {
    // Ekran kilidi açılamazsa oturum yine sürer.
  }
}
