part of '../screen_controller.dart';

/// The buttons over each frame: move it, change it, hide its translation, read it again, remove it.
extension ScreenFrameButtons on ScreenController {
  /// The buttons over each frame (when the settings want them): move it,
  /// hide or show its translation (a press held shows the original while
  /// held), read it again, remove it (× or a swipe up).
  Future<void> _syncChips(ScreenSessionState s) async {
    final m = _screen;
    if (m == null) return;
    final want = host.settings.frameButtons;
    if (!want) {
      final id = _chipDown;
      _chipTimer?.cancel();
      _chipDown = null;
      final peek = _chipPeek;
      _chipPeek = false;
      if (id != null && peek && !_hiddenAreas.containsKey(id)) await _showTranslation(id, true);
    }
    final ids = {for (final a in s.areas) a.id};
    for (final id in [..._chips.keys]) {
      if (want && ids.contains(id)) continue;
      _chips.remove(id);
      await native.removeOverlay(chipOverlayBase + id);
    }
    _hiddenAreas.removeWhere((id, _) => !ids.contains(id));
    // A hidden translation shows again when a new one comes.
    for (final a in s.areas) {
      final was = _hiddenAreas[a.id];
      if (was == null || a.status != AreaStatus.shown || was == a.translation) continue;
      _hiddenAreas.remove(a.id);
      _chips.remove(a.id);
      await _showTranslation(a.id, true);
    }
    if (!want) return;
    for (final a in s.areas) {
      if (_disposed) return;
      final hidden = _hiddenAreas.containsKey(a.id);
      final w = (chipWidth * a.scale).round(), h = (chipHeight * a.scale).round();
      final x = (a.rect.right - w).clamp(m.bounds.x, math.max<int>(m.bounds.x, m.bounds.right - w));
      var y = a.rect.y - h - (2 * a.scale).round();
      if (y < m.bounds.y) y = a.rect.y + (2 * a.scale).round();
      final key = '$hidden,$x,$y,$w,$h';
      if (_chips[a.id] == key) continue;
      _chips[a.id] = key;
      final rgba = await paintChip(w, h, hidden: hidden);
      if (_disposed) return;
      if (!host.settings.frameButtons) return;
      await native.showOverlay(chipOverlayBase + a.id, ScreenRect(x, y, w, h), rgba, interactive: true);
    }
  }

  ScreenArea? _area(int id) => _state.areas.where((a) => a.id == id).firstOrNull;

  void _onChip(int id, WidgetEvent e) {
    if (!host.settings.frameButtons) return;
    final area = _area(id);
    final scale = area?.scale ?? _monitor?.scale ?? 1;
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    switch (e.event) {
      case 'down':
        _chipDown = id;
        _chipAt = at;
        _chipSwiped = false;
        _chipPeek = false;
        _chipCell = chipCellAt(at.dx, scale);
        _chipTimer?.cancel();
        if (_chipCell == ChipCell.move) {
          _chipDown = null;
          unawaited(_moveFrame(id));
          return;
        }
        if (_chipCell == ChipCell.reshape) {
          _chipDown = null;
          unawaited(choose(watch: false, reshape: id));
          return;
        }
        _chipTimer = Timer(const Duration(milliseconds: 350), () {
          if (_chipDown != id || _chipSwiped) return;
          _chipPeek = true;
          unawaited(_showTranslation(id, false));
        });
      case 'move':
        final from = _chipAt;
        if (_chipDown != id || _chipSwiped || from == null) return;
        if (at.dy - from.dy < -18 * scale) {
          _chipSwiped = true;
          _chipTimer?.cancel();
          unawaited(_session?.remove(id));
        }
      case 'up':
        _chipTimer?.cancel();
        if (_chipDown != id) return;
        _chipDown = null;
        if (_chipSwiped) return;
        if (_chipPeek) {
          _chipPeek = false;
          unawaited(_showTranslation(id, !_hiddenAreas.containsKey(id)));
          return;
        }
        switch (_chipCell) {
          case ChipCell.eye:
            unawaited(_toggleHidden(id));
          case ChipCell.again:
            unawaited(_session?.readNow(id));
          case ChipCell.close:
            unawaited(_session?.remove(id));
          case ChipCell.move || ChipCell.reshape || null:
            break;
        }
    }
  }

  /// The translation of frame [id] shown or hidden (over it, or its window).
  Future<void> _showTranslation(int id, bool shown) async {
    await native.setOverlayShown(id, shown);
    await native.setOverlayShown(windowOverlayBase + id, shown);
  }

  Future<void> _toggleHidden(int id) async {
    final hide = !_hiddenAreas.containsKey(id);
    if (hide) {
      _hiddenAreas[id] = _area(id)?.translation ?? '';
    } else {
      _hiddenAreas.remove(id);
    }
    await _showTranslation(id, !hide);
    await _sync();
  }

  /// Drags the buttons of frame [id] with the mouse; the frame moves as far
  /// and is read where it ends up.
  Future<void> _moveFrame(int id) async {
    final area = _area(id);
    if (area == null) return;
    final moved = await native
        .dragOverlay(chipOverlayBase + id, frame: area.rect)
        .then<ScreenRect?>((r) => r, onError: (_) => null);
    if (moved == null || _disposed || _area(id)?.rect != area.rect) return;
    await _session?.moveArea(id, moved);
  }

  /// A click on the translation of frame [id] ([ScreenToolSettings.tapToClose]):
  /// a one-time frame goes, a watched one hides its translation until the
  /// text changes.
  void _onPlate(int id, WidgetEvent e) {
    // "Anywhere on the screen": a press on a translation is one anywhere (the
    // translations take the press themselves, so Android draws them as
    // opaque as set: a window that lets touches through is drawn at most 80 %).
    if (host.settings.wholeScreenTouch && host.settings.display == ScreenDisplay.over) return _onCatcher(e);
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    final scale = _area(id)?.scale ?? 1;
    final swipe = host.settings.swipeToClose;
    switch (e.event) {
      case 'down':
        _plateDown = id;
        _plateAt = at;
        _platePeekTimer?.cancel();
        if (swipe) {
          // A press held: the translation hides while held (the original).
          _platePeekTimer = Timer(platePeekAfter, () {
            if (_plateDown != id || _platePeeking != null) return;
            _platePeeking = id;
            unawaited(_session?.peek(id, true));
          });
        }
      case 'move':
        final from = _plateAt;
        if (from != null && _plateDown == id && (at - from).distance > 8 * scale) _platePeekTimer?.cancel();
      case 'up':
        _platePeekTimer?.cancel();
        final from = _plateAt;
        final was = _plateDown == id;
        _plateDown = null;
        if (_platePeeking == id) {
          _platePeeking = null;
          unawaited(_session?.peek(id, false));
          return;
        }
        if (!was || from == null) return;
        final area = _area(id);
        if (area == null) return;
        final moved = at - from;
        final gone = swipe
            // Up by a finger's width, more up than sideways.
            ? moved.dy < -plateSwipeLength * scale && moved.dy.abs() > moved.dx.abs()
            : moved.distance <= 8 * scale;
        if (!gone) return;
        if (area.watch) {
          unawaited(_toggleHidden(id));
        } else {
          unawaited(_session?.remove(id));
        }
    }
  }
}
