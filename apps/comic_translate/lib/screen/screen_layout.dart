/// The Screen Translator's windows and timings: the ids of its overlays,
/// the sizes of the ball, the menu and the bar, how long presses and notices
/// last, and what "the whole screen" stands for.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';

import 'overlay_painter.dart';
import 'screen_native.dart';

/// Overlay ids of the menu and of the bar of several frames.
const menuOverlayId = ballOverlayId + 1;
const barOverlayId = ballOverlayId + 2;

/// Sizes, logical pixels.
const ballSize = 56.0;
const menuWidth = 340.0;
const barWidth = 600.0;
const chipHeight = 24.0;

/// The buttons over a frame, logical pixels wide.
double get chipWidth => chipCellWidth * chipCells.length;

/// A press held this long on a translation hides it while held (with
/// [ScreenToolSettings.swipeToClose]); a swipe up this long (logical
/// pixels) takes it away.
const platePeekAfter = Duration(milliseconds: 300);

/// How often the screen is looked at on a phone (a turn without an event).
const screenWatchEvery = Duration(seconds: 2);
const plateSwipeLength = 40.0;

/// A touch screen (Android): the hints speak of a finger, not a mouse.
bool touchScreen = Platform.isAndroid;

/// Clicks on the ball closer than this are a double click.
const doubleClickTime = Duration(milliseconds: 250);

/// How long a notice over a frame stays ("no text found").
const noticeTime = Duration(seconds: 6);

/// The hot key of Esc (see [ScreenNative.setEscape]).
const escapeKey = 10;

/// Android: capturing the screen was stopped (from the notification, or by
/// the system): the Screen Translator turns off.
const captureStoppedKey = 11;

/// Android: the screen turned (or changed its size): everything placed by
/// the old size is placed again.
const screenChangedKey = 12;

/// Android: "Ball back" in the notification (the ball was not to be seen):
/// the screen is read again and the ball placed at its default height.
const ballBackKey = 13;

/// What "Translate the whole screen" takes on monitor [m]: the user's area
/// for a screen of its shape (upright or on its side) when one is kept and
/// still fits, else the screen without the system bars when [t] says so on
/// a phone ([touch]), else the whole screen.
ScreenRect wholeScreenArea(MonitorInfo m, ScreenToolSettings t, {required bool touch}) {
  final b = m.bounds;
  final share = t.wholeAreaFor(b.w, b.h);
  if (share != null) {
    final x = b.x + (share.x * b.w).round();
    final y = b.y + (share.y * b.h).round();
    final w = math.min((share.w * b.w).round(), b.x + b.w - x);
    final h = math.min((share.h * b.h).round(), b.y + b.h - y);
    if (w >= 12 && h >= 8) return ScreenRect(x, y, w, h);
  }
  if (touch && t.wholeNoBars && !m.work.isEmpty) return m.work;
  return b;
}
