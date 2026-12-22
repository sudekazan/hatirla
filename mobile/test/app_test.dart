import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('text scale is clamped to 1.3', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late double seen;
    await tester.pumpWidget(
      HatirlaApp(
        home: Builder(
          builder: (c) {
            seen = MediaQuery.textScalerOf(c).scale(10) / 10;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen, closeTo(1.3, 0.001));
  });

  testWidgets('locale is Turkish', (tester) async {
    await tester.pumpWidget(const HatirlaApp(home: SizedBox()));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('tr'),
    );
  });
}
