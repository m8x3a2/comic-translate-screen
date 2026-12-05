// A window shown again after it was made off the screens goes in the
// middle of one screen's work area (Codex's review of c85a87e: the middle of
// all the screens together may be on none of them).

import 'package:comic_translate/web_chat/win32_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('in the middle of the work area of one screen, its corner on the screen when larger', () {
    // Codex's screens: left (-3440, 1040)–(0, 2480), right (0, 0)–(1280, 1080);
    // the window 1100 × 820 on the right one (the cursor's).
    expect(placeInWork((0, 0, 1280, 1040), 1100, 820), (90, 110));
    expect(placeInWork((-3440, 1040, 0, 2440), 1100, 820), (-2270, 1330));
    expect(placeInWork((0, 0, 1280, 1040), 1650, 1230), (0, 0), reason: 'larger than the screen');
  });
}
