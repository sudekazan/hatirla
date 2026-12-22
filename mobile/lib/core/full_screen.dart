import 'package:flutter/services.dart';

/// Görev sırasında sistem çubuklarını gizler (Android'de alt kenardan bir
/// kaydırma önce yalnızca çubuğu gösterir, uygulamadan çıkarmaz).
/// Eklenti yoksa (testler) sessizce geçer.
Future<void> setTaskFullScreen(bool on) async {
  try {
    await SystemChrome.setEnabledSystemUIMode(
      on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  } on Object {
    // Tam ekran açılamazsa görev yine sürer.
  }
}
