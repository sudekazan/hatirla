import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/full_screen.dart';

void main() {
  testWidgets('app is full screen from the start', (t) async {
    var calls = 0;
    await t.pumpWidget(
      KeepFullScreen(apply: () async => calls++, child: const SizedBox()),
    );
    expect(calls, 1);
  });

  testWidgets('full screen comes back when the app returns', (t) async {
    var calls = 0;
    await t.pumpWidget(
      KeepFullScreen(apply: () async => calls++, child: const SizedBox()),
    );
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    expect(calls, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(calls, 2);
  });
}
