import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/enroll/enroll_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('typed invalid code shows message', (tester) async {
    phone(tester);
    final e = await tester.runAsync(AppEnv.create);
    var enrolled = false;
    await tester.pumpWidget(
      HatirlaApp(
        home: EnrollScreen(
          controller: e!.enroller,
          onEnrolled: () => enrolled = true,
          scannerBuilder: (_) => const SizedBox(),
        ),
      ),
    );
    await tester.enterText(find.byKey(const Key('enroll-code')), 'K7');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('enroll-submit')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('Kod 6 karakter olmalı.'), findsOneWidget);
    expect(enrolled, isFalse);
  });

  testWidgets('shows where the privacy text is', (tester) async {
    phone(tester);
    final e = await tester.runAsync(AppEnv.create);
    await tester.pumpWidget(
      HatirlaApp(
        home: EnrollScreen(
          controller: e!.enroller,
          onEnrolled: () {},
          scannerBuilder: (_) => const SizedBox(),
        ),
      ),
    );
    expect(
      find.text('Gizlilik metni: hatirla.sudenurkazan.com.tr/gizlilik'),
      findsOneWidget,
    );
  });

  testWidgets('scanned code enrolls', (tester) async {
    final e = await tester.runAsync(AppEnv.create);
    var enrolled = false;
    late ValueChanged<String> scan;
    await tester.pumpWidget(
      HatirlaApp(
        home: EnrollScreen(
          controller: e!.enroller,
          onEnrolled: () => enrolled = true,
          scannerBuilder: (onCode) {
            scan = onCode;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.runAsync(() async {
      scan('k7m4-qx');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(enrolled, isTrue);
    expect(e.fake.requests.single.url.path, endsWith('/enroll'));
  });
}
