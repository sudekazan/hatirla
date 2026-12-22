import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Sistem çubuklarını gizler. Android'de alt kenardan bir kaydırma önce
/// yalnızca çubuğu kısa süre gösterir, uygulamadan çıkarmaz.
/// Eklenti yoksa (testler) sessizce geçer.
Future<void> enterFullScreen() async {
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  } on Object {
    // Tam ekran açılamazsa uygulama yine çalışır.
  }
}

/// Uygulamanın tamamını tam ekran tutar: açılışta ve arka plandan her
/// dönüşte yeniden uygular.
class KeepFullScreen extends StatefulWidget {
  const KeepFullScreen({
    super.key,
    required this.child,
    this.apply = enterFullScreen,
  });

  final Widget child;
  final Future<void> Function() apply;

  @override
  State<KeepFullScreen> createState() => _KeepFullScreenState();
}

class _KeepFullScreenState extends State<KeepFullScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    unawaited(widget.apply());
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(widget.apply()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
