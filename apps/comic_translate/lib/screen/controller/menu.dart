part of '../screen_controller.dart';

/// The ball's menu as a window: opened, closed, drawn (scrolled or smaller on short screens), pressed and scrolled.
extension ScreenMenu on ScreenController {
  Future<void> toggleMenu() => _menuOpen ? closeMenu() : openMenu();

  Future<void> openMenu() async {
    if (_menuOpen || _choosing || _disposed) return;
    _monitor = await native.monitor(x: _ballRect().x, y: _ballRect().y);
    _menuOpen = true;
    _hovered = _pressed = null;
    await _paintMenu();
    if (!_menuOpen) return;
    await native.setOverlayShown(menuOverlayId, true);
    await native.watchOutside(menuOverlayId);
    await _syncEscape();
  }

  Future<void> closeMenu() async {
    if (!_menuOpen) return;
    _menuOpen = false;
    _hovered = _pressed = null;
    await native.setOverlayShown(menuOverlayId, false);
    await native.watchOutside(null);
    await _syncEscape();
  }

  void _repaintMenu() {
    _menu = null;
    if (_menuOpen) unawaited(_paintMenu());
    if (_choosing && _multi) unawaited(_paintBar());
  }

  /// Draws the menu (again while it changes; one drawing at a time).
  Future<void> _paintMenu() async {
    if (_menuPainting) {
      _menuDirty = true;
      return;
    }
    _menuPainting = true;
    try {
      do {
        _menuDirty = false;
        final m = _monitor;
        if (m == null || !_menuOpen || _disposed) return;
        final layout = _menu = _buildMenu();
        // Taller than the screen (a phone on its side): drawn smaller to fit,
        // or as large as ever and scrolled (the settings say which).
        final margin = (16 * m.scale).round();
        final room = m.work.h - margin;
        var scale = m.scale;
        final (_, full) = panelPixels(layout, scale);
        // "Smaller": whole on the screen's short side, so the same size
        // upright and on its side.
        final fit = math.min(m.work.h, m.work.w) - margin;
        if (host.settings.menuShrink && full > fit && fit > 0) scale = m.scale * fit / full;
        _menuScale = scale;
        final (w, fullH) = panelPixels(layout, scale);
        final h = room > 0 ? math.min(fullH, room) : fullH;
        _menuScrollMax = (fullH - h).toDouble();
        _menuScroll = _menuScroll.clamp(0, _menuScrollMax);
        final ball = _ballRect();
        final gap = (6 * m.scale).round();
        final x = host.settings.ballRight ? ball.x - w - gap : ball.right + gap;
        final y = (ball.y + ball.h ~/ 2 - h ~/ 3).clamp(m.work.y, math.max<int>(m.work.y, m.work.bottom - h));
        _menuRect = ScreenRect(x.clamp(m.work.x, math.max<int>(m.work.x, m.work.right - w)), y.toInt(), w, h);
        final rgba = await paintPanel(layout, scale, hovered: _hovered, pressed: _pressed, idleHelp: _l.screenBallTips);
        if (!_menuOpen || _disposed) return;
        _menuPicture = (rgba, w, fullH);
        // Taller than the window: the whole picture once, scrolled there.
        final top = _menuScroll.round();
        _menuTall = fullH > h && await native.showTallOverlay(menuOverlayId, _menuRect!, rgba, fullH: fullH, top: top);
        if (!_menuTall) await _showMenuPart();
      } while (_menuDirty);
    } finally {
      _menuPainting = false;
    }
  }

  void _onMenu(WidgetEvent e) {
    final m = _monitor;
    final layout = _menu;
    if (m == null) return;
    final scale = _menuScale ?? m.scale;
    final at = Offset(e.x / scale, (e.y + _menuScroll) / scale);
    final item = layout?.hit(at);
    switch (e.event) {
      case 'wheel':
        _scrollMenu(-e.delta / 120 * 48 * m.scale);
        return;
      case 'move' when _menuScrollMax > 0 && _menuDragFrom != null:
        final (fromY, fromScroll) = _menuDragFrom!;
        if (!_menuDragging && (e.y - fromY).abs() > 8 * m.scale) {
          // A finger dragged on the menu scrolls it; no button is pressed.
          _menuDragging = true;
          if (_pressed != null) {
            _pressed = null;
            unawaited(_paintMenu());
          }
        }
        if (_menuDragging) _scrollMenu(fromScroll - (e.y - fromY) - _menuScroll);
        return;
      case 'up' when _menuDragging:
        _menuDragging = false;
        _menuDragFrom = null;
        return;
      case 'hover':
        if (item?.id != _hovered) {
          _hovered = item?.id;
          unawaited(_paintMenu());
        }
      case 'leave':
        if (_hovered != null || _pressed != null) {
          _hovered = _pressed = null;
          unawaited(_paintMenu());
        }
      case 'down':
        _menuDragFrom = (e.y, _menuScroll);
        _menuDragging = false;
        _pressed = item?.id;
        if (_pressed != null) unawaited(_paintMenu());
      case 'move':
        break;
      case 'up':
        final pressed = _pressed;
        _pressed = null;
        if (pressed != null && pressed == item?.id) {
          unawaited(_menuAction(pressed));
        } else if (pressed != null) {
          unawaited(_paintMenu());
        }
      case 'outside':
        unawaited(closeMenu());
    }
  }

  /// The part of the menu's picture in view (all of it when it fits).
  Future<void> _showMenuPart() async {
    // One picture on its way at a time; a finger moving on meanwhile sends
    // only where it is then (no queue of old places: smooth scrolling).
    if (_menuSending) {
      _menuSendAgain = true;
      return;
    }
    _menuSending = true;
    try {
      do {
        _menuSendAgain = false;
        final picture = _menuPicture;
        final rect = _menuRect;
        if (picture == null || rect == null || !_menuOpen || _disposed) return;
        final (rgba, w, fullH) = picture;
        final top = _menuScroll.round().clamp(0, math.max(0, fullH - rect.h)).toInt();
        if (_menuTall) {
          await native.scrollOverlay(menuOverlayId, top);
          continue;
        }
        final part = rect.h >= fullH ? rgba : Uint8List.sublistView(rgba, top * w * 4, (top + rect.h) * w * 4);
        await native.showOverlay(menuOverlayId, rect, Uint8List.fromList(part), interactive: true);
      } while (_menuSendAgain);
    } finally {
      _menuSending = false;
    }
  }

  /// The menu scrolled by [by] pixels (down when positive).
  void _scrollMenu(double by) {
    final next = (_menuScroll + by).clamp(0.0, _menuScrollMax);
    if (next == _menuScroll) return;
    _menuScroll = next;
    unawaited(_showMenuPart());
  }
}
