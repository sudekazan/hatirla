import 'package:clock/clock.dart';
import 'package:hatirla/rt/rt_clock.dart';

/// Sahte zamanla ilerleyen tepki süresi saati (testWidgets içinde `clock` sahtedir).
class FakeRtClock extends RtClock {
  @override
  double nowMs() => clock.now().microsecondsSinceEpoch / 1000;
}
