import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/calibration/calibration_screen.dart';
import 'package:hatirla/calibration/frame_stats.dart';
import 'package:hatirla/rt/rt_clock.dart';

void main() {
  test('frame stats for steady 60 Hz', () {
    final s = summarizeFrameIntervals(List.filled(119, 16.667));
    expect(s.refreshRateHz, closeTo(60, 0.1));
    expect(s.frameIntervalSdMs, closeTo(0, 1e-9));
    expect(s.framesMeasured, 120);
  });

  test('frame stats max and sd', () {
    final s = summarizeFrameIntervals([10, 20]);
    expect(s.frameIntervalMeanMs, 15);
    expect(s.frameIntervalSdMs, closeTo(7.0711, 1e-4));
    expect(s.frameIntervalMaxMs, 20);
    expect(s.refreshRateHz, closeTo(1000 / 15, 1e-9));
  });

  test('refresh rate uses the median so a dropped frame does not move it', () {
    final s = summarizeFrameIntervals([...List.filled(50, 8.333), 33.3]);
    expect(s.refreshRateHz, closeTo(120, 0.1));
    expect(s.frameIntervalMaxMs, 33.3);
  });

  test('empty list is rejected', () {
    expect(() => summarizeFrameIntervals([]), throwsArgumentError);
  });

  test('waits are within 1000..3000 and there are 12', () {
    expect(calibrationWaitsMs, hasLength(12));
    expect(calibrationWaitsMs.every((w) => w >= 1000 && w <= 3000), isTrue);
    expect(calibrationTimeoutMs, 3000);
  });

  test('rt clock is monotonic and in milliseconds', () {
    final sw = Stopwatch();
    final rt = RtClock(sw);
    final a = rt.nowMs();
    final b = rt.nowMs();
    expect(sw.isRunning, isTrue);
    expect(b, greaterThanOrEqualTo(a));
  });
}
