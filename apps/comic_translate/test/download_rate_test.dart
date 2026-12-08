// Model downloads show their speed and the time left (2026-12-08).

import 'package:comic_translate/ui/settings/download_rate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('speed over the last seconds, the time left at it', () {
    final r = DownloadRate();
    r.add(Duration.zero, 0);
    r.add(const Duration(milliseconds: 500), 1000000);
    expect(r.bytesPerSecond, isNull, reason: 'less than a second');
    r.add(const Duration(seconds: 2), 4000000);
    expect(r.bytesPerSecond, 2000000);
    expect(r.left(10000000), const Duration(seconds: 3));
    // The network slows down: the old fast seconds leave the window.
    for (var s = 3; s <= 12; s++) {
      r.add(Duration(seconds: s), 4000000 + (s - 2) * 100000);
    }
    expect(r.bytesPerSecond, closeTo(100000, 1));
  });
}
