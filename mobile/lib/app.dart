import 'package:material_ui/material_ui.dart';

/// Sistem yazı ölçeğinin üst sınırı (karar 15).
const double maxTextScale = 1.3;

class HatirlaApp extends StatelessWidget {
  const HatirlaApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hatırla',
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1F5F8B),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(maxScaleFactor: maxTextScale),
          ),
          child: child!,
        );
      },
      home: home,
    );
  }
}

/// Uygulamanın kökü: [AppController] değiştikçe doğru ekranı gösterir.
class HatirlaRoot extends StatelessWidget {
  const HatirlaRoot({super.key, required this.app, required this.screenFor});

  final Listenable app;
  final Widget Function(BuildContext context) screenFor;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => screenFor(context),
  );
}
