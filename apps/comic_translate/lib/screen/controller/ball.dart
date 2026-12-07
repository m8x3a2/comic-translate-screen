part of '../screen_controller.dart';

/// The ball: drawn at its edge, pressed, dragged, back after a turn of the screen.
extension ScreenBall on ScreenController {
  /// The ball's rectangle at the chosen edge and height.
  ScreenRect _ballRect() {
    final m = _monitor!;
    final s = host.settings;
    final size = (ballSize * m.scale).round();
    final margin = (4 * m.scale).round();
    final x = s.ballRight ? m.work.right - size - margin : m.work.x + margin;
    final y = (m.work.y + (s.ballY * (m.work.h - size)).round()).clamp(
      m.work.y,
      math.max<int>(m.work.y, m.work.bottom - size),
    );
    return ScreenRect(x, y.toInt(), size, size);
  }

  Future<void> _paintBall() async {
    final m = _monitor;
    if (m == null || _disposed) return;
    final s = _state;
    final ring = _error != null || s.areas.any((a) => a.status == AreaStatus.failed)
        ? const Color(0xFFE57373)
        : s.busy
        ? const Color(0xFF40C4FF)
        : s.areas.any((a) => a.status == AreaStatus.empty)
        ? const Color(0xFFFFB74D)
        : s.watching && !s.paused
        ? const Color(0xFF69F0AE)
        : const Color(0xFFB0BEC5);
    final rect = _ballRect();
    final key = '${rect.x},${rect.y},${rect.w},${ring.toARGB32()},${s.areas.length}';
    if (key == _ballKey) return;
    _ballKey = key;
    final rgba = await paintBall(rect.w, fill: const Color(0xFF3949AB), ring: ring, count: s.areas.length);
    if (_disposed) return;
    await native.showOverlay(ballOverlayId, rect, rgba, interactive: true);
  }

  /// A click opens or closes the menu, a double click translates the whole
  /// screen, a press held shows the original while held, a drag moves the
  /// ball (it sticks to the nearest side).
  void _onBall(WidgetEvent e) {
    final scale = _monitor?.scale ?? 1;
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    switch (e.event) {
      case 'down':
        _ballDown = at;
        _ballMoved = false;
        _peekTimer?.cancel();
        _peekTimer = Timer(const Duration(milliseconds: 400), () {
          if (_ballDown == null || _ballMoved || _session == null) return;
          _clickTimer?.cancel();
          _clickTimer = null;
          _peeking = true;
          unawaited(_session!.showOriginal(true));
        });
      case 'move':
        final down = _ballDown;
        if (down == null || _peeking || _ballMoved) return;
        if ((at - down).distance > 5 * scale) {
          _ballMoved = true;
          _peekTimer?.cancel();
          unawaited(_dragBall());
        }
      case 'up':
        _peekTimer?.cancel();
        final was = _ballDown != null;
        _ballDown = null;
        if (_peeking) {
          _peeking = false;
          unawaited(_session?.showOriginal(false));
        } else if (was && !_ballMoved) {
          if (_clickTimer != null) {
            _clickTimer!.cancel();
            _clickTimer = null;
            unawaited(_ballAction('whole'));
          } else {
            _clickTimer = Timer(doubleClickTime, () {
              _clickTimer = null;
              unawaited(toggleMenu());
            });
          }
        }
      case 'right':
        unawaited(toggleMenu());
    }
  }

  Future<void> _ballAction(String id) async {
    await closeMenu();
    await _menuAction(id);
  }

  Future<void> _dragBall() async {
    if (_monitor == null) return;
    await closeMenu();
    final at = await native.dragOverlay(ballOverlayId);
    // The screen as it is now (it may have turned since the ball was put).
    final m = _monitor = await native.monitor(x: at.x + at.w ~/ 2, y: at.y + at.h ~/ 2);
    _ballDown = null;
    final right = at.x + at.w / 2 > m.work.x + m.work.w / 2;
    final span = math.max(1, m.work.h - at.h);
    final y = ((at.y - m.work.y) / span).clamp(0.0, 1.0);
    await host.change((s) => s.copyWith(ballRight: right, ballY: y));
    _ballKey = null;
    await _paintBall();
  }

  /// The screen turned or changed its size: the menu and a frame being
  /// chosen go, the ball is put by the new size, the one-time translations
  /// (placed for the old one) go; watched frames stay.
  Future<void> screenChanged() async {
    if (_disposed) return;
    final before = _monitor;
    final now = await _readScreen();
    // Only the system bars came or went (a game going full screen): the
    // screen is the same, the translations stay where they are; the ball
    // keeps to the new work area.
    // A turn by 180° keeps the size: the rotation tells it (Android).
    final barsOnly =
        before != null &&
        before.bounds == now.bounds &&
        ScreenController._turnOf(before) == ScreenController._turnOf(now);
    if (!barsOnly) {
      await closeMenu();
      if (_choosing) {
        await native.closeChooser();
        await _finish(const []);
      }
    }
    _monitor = now;
    _ballKey = null;
    await _paintBall();
    final m = _monitor;
    if (m != null) {
      final ball = _ballRect();
      _session?.log?.info('screen_ball', {
        'ball': [ball.x, ball.y, ball.w, ball.h],
        'work': [m.work.x, m.work.y, m.work.w, m.work.h],
        if (barsOnly) 'bars_only': true,
      });
    }
    if (barsOnly) {
      if (_menuOpen) unawaited(_paintMenu());
      return;
    }
    await _session?.clearOnce();
  }

  /// The ball placed again from scratch: the screen read anew, its window
  /// made again at the default height of its side (it was lost somewhere).
  Future<void> ballBack() async {
    if (_disposed) return;
    _session?.log?.info('screen_ball_back', {});
    await native.removeOverlay(ballOverlayId);
    if (host.settings.ballY != ScreenToolSettings().ballY) {
      await host.change((s) => s.copyWith(ballY: ScreenToolSettings().ballY));
    }
    await screenChanged();
  }
}
