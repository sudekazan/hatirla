import 'dart:async';
import 'dart:math';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';

import '../data/models.dart';

/// Kare aralıklarının özeti. Yenileme hızı ortancadan hesaplanır (kaçan kareler etkilemez).
CalibrationSummary summarizeFrameIntervals(List<double> intervalsMs) {
  if (intervalsMs.isEmpty) {
    throw ArgumentError.value(intervalsMs, 'intervalsMs', 'Boş ölçüm');
  }
  final n = intervalsMs.length;
  final mean = intervalsMs.reduce((a, b) => a + b) / n;
  final sd = n < 2
      ? 0.0
      : sqrt(
          intervalsMs
                  .map((x) => (x - mean) * (x - mean))
                  .reduce((a, b) => a + b) /
              (n - 1),
        );
  final sorted = [...intervalsMs]..sort();
  final median = n.isOdd
      ? sorted[n ~/ 2]
      : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
  return CalibrationSummary(
    refreshRateHz: 1000 / median,
    frameIntervalMeanMs: mean,
    frameIntervalSdMs: sd,
    frameIntervalMaxMs: sorted.last,
    framesMeasured: n + 1,
  );
}

/// [window] boyunca her karede yeniden çizim ister ve motorun bildirdiği kare
/// zamanlarının (`vsyncStart`) aralıklarını döner.
Future<List<double>> measureFrameIntervals(Duration window) async {
  final binding = SchedulerBinding.instance;
  final starts = <int>[];
  void onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      starts.add(t.timestampInMicroseconds(FramePhase.vsyncStart));
    }
  }

  var running = true;
  void tick(Duration _) {
    if (running) binding.scheduleFrameCallback(tick);
  }

  binding.addTimingsCallback(onTimings);
  binding.scheduleFrameCallback(tick);
  await Future<void>.delayed(window);
  running = false;
  // Kare zamanları motor tarafından toplu bildirilir; son grubun gelmesini bekle.
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  binding.removeTimingsCallback(onTimings);
  starts.sort();
  return [
    for (var i = 1; i < starts.length; i++) (starts[i] - starts[i - 1]) / 1000,
  ];
}
