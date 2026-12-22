import 'package:clock/clock.dart';
import 'package:hatirla/rt/rt_clock.dart';

/// Sahte zamanla ilerleyen tepki süresi saati (testWidgets içinde `clock` sahtedir).
class FakeRtClock extends RtClock {
  @override
  double nowMs() => clock.now().microsecondsSinceEpoch / 1000;
}

/// Elle ilerletilen tepki süresi saati: `t` ne ise `nowMs()` odur.
class ManualRtClock extends RtClock {
  double t = 0;

  @override
  double nowMs() => t;
}
