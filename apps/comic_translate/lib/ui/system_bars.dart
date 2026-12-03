/// Android's status and navigation bars: "Full screen" (Settings → General)
/// hides them through the activity's insets controller (`MainActivity.kt`,
/// channel `cts/system_bars`); Flutter's SystemChrome immersive mode no
/// longer does on Android 16 and later with the target API 36. A swipe from
/// the edge shows the bars, the program lays out around them
/// ([SystemBarsFrame]), and they are hidden again [hideAgainAfter] later,
/// unless full screen was turned off meanwhile. Elsewhere: nothing.
/// New in this project (the Android port).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class SystemBars {
  SystemBars({
    Future<Object?> Function(String method, Object? argument)? invoke,
    this.hideAgainAfter = const Duration(seconds: 4),
    bool? android,
  }) : _invoke = invoke ?? _channelInvoke,
       _android = android ?? Platform.isAndroid;

  static const channel = MethodChannel('cts/system_bars');

  static Future<Object?> _channelInvoke(String method, Object? argument) => channel.invokeMethod(method, argument);

  final Future<Object?> Function(String method, Object? argument) _invoke;
  final bool _android;
  final Duration hideAgainAfter;

  bool _fullScreen = false;
  Timer? _again;

  bool get fullScreen => _fullScreen;

  /// Whether hiding the bars again is waiting.
  bool get hidingAgain => _again?.isActive ?? false;

  /// Full screen on or off (off: a pending hiding is dropped).
  Future<void> set(bool on) async {
    _fullScreen = on;
    _again?.cancel();
    _again = null;
    if (!_android) return;
    try {
      await _invoke('setFullScreen', on);
    } on MissingPluginException {
      // An older build of the activity: Flutter's own mode, as before.
      await SystemChrome.setEnabledSystemUIMode(on ? SystemUiMode.immersive : SystemUiMode.edgeToEdge);
    } on PlatformException {
      // Told nowhere: the bars stay as they are.
    }
  }

  /// The window's system padding changed: [barsShown] when the bars are on
  /// the screen (swiped in). In full screen they go again a moment later.
  void barsChanged({required bool barsShown}) {
    if (!_fullScreen || !barsShown) return;
    _again?.cancel();
    _again = Timer(hideAgainAfter, () {
      _again = null;
      if (_fullScreen) unawaited(set(true));
    });
  }

  void dispose() {
    _again?.cancel();
    _again = null;
  }
}
