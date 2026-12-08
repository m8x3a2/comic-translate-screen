/// The speed of a model download and the time left (the owner's wish of
/// 2026-12-08), over the last few seconds so it follows the network.
library;

class DownloadRate {
  DownloadRate({this.window = const Duration(seconds: 5)});

  /// How far back the speed is measured.
  final Duration window;

  final _points = <(Duration, int)>[];

  /// [received] bytes so far at [at] (time since any fixed start).
  void add(Duration at, int received) {
    _points.add((at, received));
    while (_points.length > 2 && at - _points[1].$1 >= window) {
      _points.removeAt(0);
    }
  }

  /// Bytes a second; null until a second has gone by.
  double? get bytesPerSecond {
    if (_points.length < 2) return null;
    final (t0, b0) = _points.first;
    final (t1, b1) = _points.last;
    final ms = (t1 - t0).inMilliseconds;
    if (ms < 1000) return null;
    return (b1 - b0) * 1000 / ms;
  }

  /// The time left for [total] bytes at the speed now; null when unknown.
  Duration? left(int total) {
    final speed = bytesPerSecond;
    if (speed == null || speed <= 0 || _points.isEmpty) return null;
    final rest = total - _points.last.$2;
    return Duration(seconds: (rest / speed).ceil().clamp(0, 999999));
  }
}
