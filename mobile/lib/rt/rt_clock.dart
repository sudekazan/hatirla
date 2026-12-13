/// Tepki süresi saati: uygulama boyunca tek, hiç durmayan bir `Stopwatch` (karar 14).
class RtClock {
  RtClock([Stopwatch? sw]) : _sw = sw ?? Stopwatch() {
    if (!_sw.isRunning) _sw.start();
  }

  final Stopwatch _sw;

  /// Saat başladığından beri geçen süre (ms, mikrosaniye çözünürlüğüyle).
  double nowMs() => _sw.elapsedMicroseconds / 1000;
}
