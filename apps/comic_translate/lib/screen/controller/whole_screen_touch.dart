part of '../screen_controller.dart';

/// "Anywhere on the screen": the catcher over the screen and the one pass that hides or shows every translation.
extension ScreenWholeScreenTouch on ScreenController {
  /// The catcher over the whole screen while a translation is shown and
  /// [ScreenToolSettings.wholeScreenTouch] is on; gone otherwise (the app
  /// gets its touches again).
  Future<void> _syncCatcher(ScreenSessionState s) async {
    final m = _screen;
    // A translation seen: shown, not hidden by its eye or a swipe, not under
    // "Original", over its text (in a window of its own there is no such way).
    // A press going on keeps the catcher until it ends.
    final seen =
        !s.originalShown && s.areas.any((a) => a.status == AreaStatus.shown && !_hiddenAreas.containsKey(a.id));
    final want =
        host.settings.wholeScreenTouch &&
        host.settings.display == ScreenDisplay.over &&
        m != null &&
        (seen || _catcherAt != null || _catcherPeeking);
    final rect = want ? m.bounds : null;
    if (rect == _catcher) return;
    if (_catcher != null) {
      _catcher = null;
      await native.removeOverlay(catcherOverlayId);
    }
    if (rect == null || rect.isEmpty || _disposed) return;
    // Alpha 1 of 255: not seen, still a window that takes every press.
    final faint = Uint8List(rect.w * rect.h * 4);
    for (var i = 3; i < faint.length; i += 4) {
      faint[i] = 1;
    }
    _catcher = rect;
    await native.showOverlay(catcherOverlayId, rect, faint, interactive: true);
    _session?.log?.info('screen_catcher', {'shown': true, 'rect': rect.toMap()});
  }

  /// Every frame with a translation shown.
  List<ScreenArea> get _shownAreas => [
    for (final a in _state.areas)
      if (a.status == AreaStatus.shown && !_hiddenAreas.containsKey(a.id)) a,
  ];

  /// All the translations hidden ([on]) or shown again, as the latest press
  /// wants; completes once they are so.
  Future<void> _peekAll(bool on) {
    _peekWant = on;
    return _peekPass ??= _peekRun().whenComplete(() => _peekPass = null);
  }

  Future<void> _peekRun() async {
    while (!_disposed) {
      if (_peekWant) {
        final next = _shownAreas.where((a) => !_peeked.contains(a.id)).firstOrNull;
        if (next == null) return;
        _peeked.add(next.id);
        await _session?.peek(next.id, true);
      } else {
        if (_peeked.isEmpty) return;
        final id = _peeked.first;
        _peeked.remove(id);
        await _session?.peek(id, false);
      }
    }
  }

  /// A press anywhere ([ScreenToolSettings.wholeScreenTouch]): held, every
  /// translation hides while held (the original); a swipe up takes them all
  /// away (a watched frame's hides until its text changes).
  void _onCatcher(WidgetEvent e) {
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    final scale = _screen?.scale ?? 1;
    switch (e.event) {
      case 'down':
        _catcherAt = at;
        _catcherTimer?.cancel();
        _catcherTimer = Timer(platePeekAfter, () {
          if (_catcherAt == null || _catcherPeeking) return;
          _catcherPeeking = true;
          unawaited(_peekAll(true));
        });
      case 'move':
        final from = _catcherAt;
        if (from != null && (at - from).distance > 8 * scale) _catcherTimer?.cancel();
      case 'up':
        _catcherTimer?.cancel();
        final from = _catcherAt;
        _catcherAt = null;
        if (_catcherPeeking) {
          _catcherPeeking = false;
          unawaited(_peekAll(false).then((_) => _sync()));
          return;
        }
        // The press over: the catcher goes when nothing is seen any more.
        unawaited(_sync());
        if (from == null) return;
        final moved = at - from;
        // Up by a finger's width, more up than sideways.
        if (moved.dy < -plateSwipeLength * scale && moved.dy.abs() > moved.dx.abs()) {
          _session?.log?.info('screen_catcher_swipe', {'frames': _shownAreas.length});
          for (final a in _shownAreas) {
            if (a.watch) {
              unawaited(_toggleHidden(a.id));
            } else {
              unawaited(_session?.remove(a.id));
            }
          }
        }
    }
  }
}
