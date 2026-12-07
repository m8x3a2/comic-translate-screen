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

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android: the screen turns with the phone (`auto`), or stays upright
/// (`portrait`) or on its side (`landscape`; either way round).
Future<void> applyOrientation(String orientation) async {
  if (!Platform.isAndroid) return;
  await SystemChrome.setPreferredOrientations(switch (orientation) {
    'portrait' => const [DeviceOrientation.portraitUp],
    'landscape' => const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    _ => const [],
  });
}

class SystemBars {
  SystemBars({
    Future<Object?> Function(String method, Object? argument)? invoke,
    this.hideAgainAfter = const Duration(seconds: 4),
    bool? android,
  }) : _invoke = invoke ?? _channelInvoke,
       _android = android ?? Platform.isAndroid {
    // The activity tells when the bars come and go (Android 11 and later).
    if (invoke == null && _android) {
      channel.setMethodCallHandler((call) async {
        if (call.method != 'bars') return;
        final on = call.arguments == true;
        reported = true;
        shown.value = on;
        barsChanged(barsShown: on);
      });
    }
  }

  /// Whether the status or the navigation bar is on the screen now. Until
  /// the activity says otherwise they are (the program keeps out from under
  /// them).
  static final shown = ValueNotifier<bool>(true);

  /// The activity tells about the bars ([shown]); otherwise (older Android)
  /// they are guessed from the window's padding.
  static bool reported = false;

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
