part of '../screen_controller.dart';

/// "Translate the whole screen" and the area of the user's it stands for.
extension ScreenWholeScreen on ScreenController {
  /// The whole monitor under the ball, once.
  Future<void> translateWholeScreen() async {
    final ball = _ballRect();
    final m = await native.monitor(x: ball.x, y: ball.y);
    _monitor = m;
    final area = wholeScreenArea(m, host.settings, touch: touchScreen);
    _session?.log?.info('screen_whole', {
      'own': host.settings.wholeAreaFor(m.bounds.w, m.bounds.h) != null,
      'no_bars': host.settings.wholeNoBars,
      'w': area.w,
      'h': area.h,
    });
    await _session?.addArea(area, watch: false, whole: host.settings.whole);
  }

  /// Area [r] drawn on monitor [m] kept as what "the whole screen" stands
  /// for there (upright or on its side).
  Future<void> _keepWholeArea(MonitorInfo m, ScreenRect r) async {
    final b = m.bounds;
    final x = ((r.x - b.x) / b.w).clamp(0.0, 1.0);
    final y = ((r.y - b.y) / b.h).clamp(0.0, 1.0);
    final share = ScreenShare(x, y, (r.w / b.w).clamp(0.0, 1.0 - x), (r.h / b.h).clamp(0.0, 1.0 - y));
    await host.change((t) => t.withWholeArea(b.w, b.h, share));
    await _paintBall();
  }
}
